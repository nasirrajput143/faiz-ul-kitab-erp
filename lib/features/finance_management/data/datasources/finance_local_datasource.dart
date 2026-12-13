import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/financial_transaction_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';

abstract class FinanceLocalDataSource {
  Future<List<FeeVoucherModel>> getFeeVouchers();
  Future<List<FinancialTransactionModel>> getTransactions();
  Future<void> createFeeVoucher(FeeVoucherModel voucher);
  Future<void> submitFeePayment(String voucherId, double amountPaid);
  Future<void> deleteFeeVoucher(String voucherId);
  Future<void> addExpenseTransaction(FinancialTransactionModel transaction);
  Future<void> deleteTransaction(String transactionId);
}

/// In-memory finance store with NO seed/demo data.
///
/// Phase 2: the app reads finance data from Supabase. This local store only
/// exists for tests and for repository constructions without a remote
/// datasource; it starts empty so demo vouchers can never leak into the
/// real app. Tests may pass [initialVouchers] / [initialTransactions] to
/// seed it explicitly.
class FinanceLocalDataSourceImpl implements FinanceLocalDataSource {
  final List<FeeVoucherModel> _vouchers;
  final List<FinancialTransactionModel> _transactions;

  FinanceLocalDataSourceImpl({
    List<FeeVoucherModel> initialVouchers = const [],
    List<FinancialTransactionModel> initialTransactions = const [],
  })  : _vouchers = List.of(initialVouchers),
        _transactions = List.of(initialTransactions);

  @override
  Future<List<FeeVoucherModel>> getFeeVouchers() async {
    return List.unmodifiable(_vouchers);
  }

  @override
  Future<List<FinancialTransactionModel>> getTransactions() async {
    return List.unmodifiable(_transactions);
  }

  @override
  Future<void> createFeeVoucher(FeeVoucherModel voucher) async {
    _vouchers.insert(0, voucher);
  }

  @override
  Future<void> submitFeePayment(String voucherId, double amountPaid) async {
    if (amountPaid <= 0) {
      throw Exception('Payment amount must be greater than zero.');
    }
    // Mirror the remote semantics: match by voucher id, otherwise treat the
    // key as a roll number and pay its first voucher with a balance due.
    var index = _vouchers.indexWhere((v) => v.id == voucherId);
    if (index == -1) {
      index = _vouchers.indexWhere(
          (v) => v.rollNumber == voucherId && v.remainingAmount > 0);
    }
    if (index == -1) {
      throw Exception(
        'No fee voucher found for "$voucherId". Enter a valid voucher ID '
        'or a roll number with an outstanding balance.',
      );
    }

    final old = _vouchers[index];
    final newPaid = old.paidAmount + amountPaid;
    final newStatus = newPaid >= old.totalAmount
        ? FeeStatus.paid
        : (newPaid > 0 ? FeeStatus.partial : FeeStatus.pending);

    _vouchers[index] = FeeVoucherModel(
      id: old.id,
      studentId: old.studentId,
      studentName: old.studentName,
      rollNumber: old.rollNumber,
      month: old.month,
      totalAmount: old.totalAmount,
      paidAmount: newPaid,
      status: newStatus,
      dueDate: old.dueDate,
      paymentDate: DateTime.now(),
    );

    final stamp = DateTime.now().millisecondsSinceEpoch.toString();
    _transactions.insert(
      0,
      FinancialTransactionModel(
        id: 'tx_$stamp',
        title: 'Fee Collection - ${old.studentName}',
        category: 'Tuition Fee',
        amount: amountPaid,
        type: TransactionType.income,
        date: DateTime.now(),
        referenceNumber: 'REC-${stamp.substring(stamp.length - 6)}',
      ),
    );
  }

  @override
  Future<void> deleteFeeVoucher(String voucherId) async {
    _vouchers.removeWhere((v) => v.id == voucherId);
  }

  @override
  Future<void> addExpenseTransaction(
      FinancialTransactionModel transaction) async {
    _transactions.insert(0, transaction);
  }

  @override
  Future<void> deleteTransaction(String transactionId) async {
    _transactions.removeWhere((t) => t.id == transactionId);
  }
}
