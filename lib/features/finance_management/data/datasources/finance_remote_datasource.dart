import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/financial_transaction_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/finance_math.dart';

abstract class FinanceRemoteDataSource {
  Future<List<FeeVoucherModel>> getFeeVouchers();
  Future<List<FeeVoucherModel>> getVouchersForStudent(String studentId);
  Future<List<FinancialTransactionModel>> getTransactions();
  Future<void> createFeeVoucher(FeeVoucherModel voucher);

  /// Collects [amountPaid] against a voucher (by id or roll number),
  /// recording a fee_payments row with [method] when Phase 6b is set
  /// up; before that SQL runs it falls back to the voucher-only
  /// update and reports historyRecorded=false.
  Future<FeePaymentResult> submitFeePayment(
    String voucherId,
    double amountPaid, {
    PaymentMethod method = PaymentMethod.cash,
  });
  Future<void> deleteFeeVoucher(String voucherId);

  /// Inserts any ledger entry (income or expense) despite the legacy name.
  Future<void> addExpenseTransaction(FinancialTransactionModel transaction);
  Future<void> deleteTransaction(String transactionId);
}

/// Finance backed by the real Supabase `fee_vouchers` and
/// `financial_transactions` tables.
///
/// Phase 2 removed the hardcoded demo vouchers/transactions that were
/// silently shown whenever the query failed or the table was empty. Errors
/// now propagate to the UI and an empty table shows an empty state.
class FinanceRemoteDataSourceImpl implements FinanceRemoteDataSource {
  final SupabaseClientService? supabaseService;

  FinanceRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  @override
  Future<List<FeeVoucherModel>> getFeeVouchers() async {
    final data = await _client
        .from('fee_vouchers')
        .select()
        .order('due_date', ascending: false);
    return (data as List<dynamic>)
        .map((item) =>
            FeeVoucherModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<List<FeeVoucherModel>> getVouchersForStudent(String studentId) async {
    final query = _client.from('fee_vouchers').select();
    final data = isUuidValue(studentId)
        ? await query
            .eq('student_id', studentId)
            .order('due_date', ascending: false)
        : await query
            .eq('roll_number', studentId)
            .order('due_date', ascending: false);
    return (data as List<dynamic>)
        .map((item) =>
            FeeVoucherModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<List<FinancialTransactionModel>> getTransactions() async {
    final data = await _client
        .from('financial_transactions')
        .select()
        .order('date', ascending: false);
    return (data as List<dynamic>)
        .map((item) => FinancialTransactionModel.fromJson(
            Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<void> createFeeVoucher(FeeVoucherModel voucher) async {
    await _client.from('fee_vouchers').insert(voucher.toSupabaseJson());
  }

  @override
  Future<FeePaymentResult> submitFeePayment(
    String voucherId,
    double amountPaid, {
    PaymentMethod method = PaymentMethod.cash,
  }) async {
    if (amountPaid <= 0) {
      throw Exception('Payment amount must be greater than zero.');
    }
    final key = voucherId.trim();
    final voucher = await _resolveVoucher(key);
    if (voucher == null) {
      throw Exception(
        'No fee voucher found for "$key". Enter a valid voucher ID or a '
        'roll number with an outstanding balance.',
      );
    }

    // Phase 5 overpayment block: never collect more than the balance
    // still due on this voucher (checked against the live record, so
    // a stale screen cannot over-collect either). Phase 6b: balance
    // is payable (total - discount + fine) - paid.
    if (amountPaid > voucher.remainingAmount) {
      throw UserFacingException(
        urduMessage: voucher.remainingAmount <= 0
            ? 'اس واؤچر کی فیس پہلے ہی مکمل ادا ہو چکی ہے۔'
            : 'رقم بقایا (${formatPkr(voucher.remainingAmount)}) سے زیادہ ہے۔ '
                'براہ کرم درست رقم درج کریں۔',
        englishMessage: voucher.remainingAmount <= 0
            ? 'This voucher is already fully paid.'
            : 'Amount exceeds the remaining balance '
                '(${formatPkr(voucher.remainingAmount)}). '
                'Please enter the correct amount.',
      );
    }

    final newPaid = voucher.paidAmount + amountPaid;
    final newStatus = voucherStatusFor(
      payableAmount: voucher.payableAmount,
      paidAmount: newPaid,
    );
    final today = _dateOnly(DateTime.now());

    // Phase 6b: record the payment row FIRST. If fee_payments does
    // not exist yet, fall back to the old voucher-only flow (the UI
    // shows the Urdu setup notice); any other failure aborts before
    // anything changes. If the voucher update then fails, the payment
    // row is removed again best-effort so history never claims money
    // the voucher does not show.
    String? paymentRowId;
    var historyRecorded = true;
    try {
      final inserted = await _client
          .from('fee_payments')
          .insert({
            'voucher_id': voucher.id,
            'amount': amountPaid,
            'method': method.name,
          })
          .select('id')
          .single();
      paymentRowId = inserted['id']?.toString();
    } catch (e) {
      if (!isPhase6bSetupMissing(e)) rethrow;
      historyRecorded = false;
    }

    try {
      await _client.from('fee_vouchers').update({
        'paid_amount': newPaid,
        'status': newStatus.name,
        'payment_date': today,
      }).eq('id', voucher.id);
    } catch (e) {
      if (paymentRowId != null) {
        try {
          await _client.from('fee_payments').delete().eq('id', paymentRowId);
        } catch (_) {
          // Best effort only; the original error is what matters.
        }
      }
      rethrow;
    }

    await _client.from('financial_transactions').insert({
      'title': 'Fee Collection - ${voucher.studentName}',
      'category': 'Tuition Fee',
      'amount': amountPaid,
      'type': 'income',
      'date': today,
      'reference_number': 'REC-${_shortSuffix()}',
    });

    // Phase 7c audit (fire-and-forget, silent pre-SQL).
    AuditLogger.log(
      AuditActions.feeCollected,
      'fee_voucher',
      entityId: voucher.id,
      summary: 'Collected Rs $amountPaid from ${voucher.studentName} '
          '(Roll ${voucher.rollNumber}, ${voucher.month}) '
          'via ${method.name}',
    );
    return FeePaymentResult(
      historyRecorded: historyRecorded,
      voucherId: voucher.id,
    );
  }

  /// Resolves [key] as a voucher uuid, or as a roll number whose latest
  /// voucher with an outstanding balance receives the payment.
  Future<FeeVoucherModel?> _resolveVoucher(String key) async {
    if (isUuidValue(key)) {
      final data = await _client
          .from('fee_vouchers')
          .select()
          .eq('id', key)
          .maybeSingle();
      if (data == null) return null;
      return FeeVoucherModel.fromJson(Map<String, dynamic>.from(data));
    }
    final vouchers = await getVouchersForStudent(key);
    for (final voucher in vouchers) {
      if (voucher.remainingAmount > 0) return voucher;
    }
    return null;
  }

  @override
  Future<void> deleteFeeVoucher(String voucherId) async {
    if (!isUuidValue(voucherId)) {
      throw Exception('This voucher has no saved record to delete.');
    }
    await _client.from('fee_vouchers').delete().eq('id', voucherId);
  }

  @override
  Future<void> addExpenseTransaction(
      FinancialTransactionModel transaction) async {
    await _client
        .from('financial_transactions')
        .insert(transaction.toSupabaseJson());
  }

  @override
  Future<void> deleteTransaction(String transactionId) async {
    if (!isUuidValue(transactionId)) {
      throw Exception('This entry has no saved record to delete.');
    }
    await _client
        .from('financial_transactions')
        .delete()
        .eq('id', transactionId);
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static String _shortSuffix() {
    final stamp = DateTime.now().millisecondsSinceEpoch.toString();
    return stamp.substring(stamp.length - 6);
  }
}
