import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/finance_math.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';

/// Result of a bulk-generation preview: the pure [plan] plus whether
/// structures/concessions were unavailable because phase6b SQL has
/// not run (generation can still proceed with a manual amount).
class BulkGenerationPreview {
  final GenerationPlan plan;
  final bool structuresUnavailable;
  final bool concessionsUnavailable;

  const BulkGenerationPreview({
    required this.plan,
    this.structuresUnavailable = false,
    this.concessionsUnavailable = false,
  });

  bool get setupIncomplete => structuresUnavailable || concessionsUnavailable;
}

/// Extra finance-overview figures (Phase 6b). Donations are reported
/// as fund balances only — they are NOT financial_transactions and
/// never enter fee income/net. [payrollPaidTotal] is derived from
/// paid payslips, not copied into the expense ledger, so salary must
/// not also be entered as a ledger expense (that would double-count).
class FinanceOverviewExtras {
  final List<DonationFund> funds;
  final double donationsTotal;
  final double payrollPaidTotal;
  final bool setupMissing;

  const FinanceOverviewExtras({
    this.funds = const [],
    this.donationsTotal = 0,
    this.payrollPaidTotal = 0,
    this.setupMissing = false,
  });
}

/// Phase 6b finance depth datasource: fee structures, concessions,
/// bulk generation, manual discount / late fine, payment history +
/// reversal, donation funds.
///
/// Graceful degradation: every method converts a missing-table/column
/// error into [Phase6bSetupException] (Urdu message naming
/// supabase/phase6b_finance.sql) EXCEPT bulk generation and overview
/// extras, which keep working with manual amounts / empty extras and
/// report the setup gap instead. Existing finance (vouchers,
/// collection, ledger) lives in finance_remote_datasource.dart and is
/// untouched by setup state.
class FinanceDepthRemoteDataSource {
  final SupabaseClientService? supabaseService;

  FinanceDepthRemoteDataSource({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } catch (e) {
      if (isPhase6bSetupMissing(e)) throw const Phase6bSetupException();
      rethrow;
    }
  }

  List<Map<String, dynamic>> _rows(Object? data) => (data as List)
      .map((item) => Map<String, dynamic>.from(item as Map))
      .toList();

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  // -------------------------------------------------------------------------
  // Fee structures
  // -------------------------------------------------------------------------

  Future<List<FeeStructure>> getFeeStructures() => _guard(() async {
        final data = await _client
            .from('fee_structures')
            .select()
            .order('class_name', ascending: true);
        return _rows(data).map(FeeStructure.fromJson).toList();
      });

  Future<void> saveFeeStructure({
    String? id,
    String? classId,
    required String className,
    required double monthlyAmount,
    required List<AmountRow> heads,
    required String academicYear,
  }) =>
      _guard(() async {
        final payload = <String, dynamic>{
          'class_id':
              (classId != null && isUuidValue(classId)) ? classId : null,
          'class_name': className.trim(),
          'monthly_amount': resolveMonthlyAmount(
            monthlyAmount: monthlyAmount,
            heads: heads,
          ),
          'heads':
              AmountRow.listToJson(heads.where((h) => h.amount > 0).toList()),
          'academic_year':
              academicYear.trim().isEmpty ? null : academicYear.trim(),
          'is_active': true,
          'updated_at': DateTime.now().toIso8601String(),
        };
        if (id != null && isUuidValue(id)) {
          await _client.from('fee_structures').update(payload).eq('id', id);
        } else {
          await _client.from('fee_structures').insert(payload);
        }
      });

  Future<void> setFeeStructureActive(String id, bool isActive) =>
      _guard(() async {
        await _client
            .from('fee_structures')
            .update({'is_active': isActive}).eq('id', id);
      });

  // -------------------------------------------------------------------------
  // Concessions
  // -------------------------------------------------------------------------

  Future<Map<String, ({String name, String roll})>> _studentNames() async {
    final data =
        await _client.from('students').select('id, full_name, roll_number');
    return {
      for (final row in _rows(data))
        row['id'].toString(): (
          name: row['full_name']?.toString() ?? '',
          roll: row['roll_number']?.toString() ?? '',
        ),
    };
  }

  Future<List<StudentConcession>> getConcessions({String? studentId}) =>
      _guard(() async {
        var query = _client.from('student_concessions').select();
        if (studentId != null && studentId.isNotEmpty) {
          query = query.eq('student_id', studentId);
        }
        final data = await query.order('created_at', ascending: false);
        final names = await _studentNames();
        return _rows(data)
            .map((row) => StudentConcession.fromJson(
                  row,
                  studentName: names[row['student_id'].toString()]?.name ?? '',
                  rollNumber: names[row['student_id'].toString()]?.roll ?? '',
                ))
            .toList();
      });

  Future<void> addConcession({
    required String studentId,
    required ConcessionType type,
    required ConcessionMode mode,
    required double value,
    required String reason,
  }) =>
      _guard(() async {
        await _client.from('student_concessions').insert({
          'student_id': studentId,
          'type': type.name,
          'mode': mode.name,
          'value': value,
          'reason': reason.trim().isEmpty ? null : reason.trim(),
          'is_active': true,
        });
      });

  Future<void> setConcessionActive(String id, bool isActive) =>
      _guard(() async {
        await _client
            .from('student_concessions')
            .update({'is_active': isActive}).eq('id', id);
      });

  // -------------------------------------------------------------------------
  // Bulk monthly generation
  // -------------------------------------------------------------------------

  /// Builds the generation plan for [month]. [classId]/[className]
  /// restrict to one class (null/empty = all active students).
  /// Structures/concessions that do not exist yet (phase6b not run)
  /// degrade to empty + flags on the preview, so manual-amount
  /// generation for all students still works before the SQL.
  Future<BulkGenerationPreview> previewBulkGeneration({
    required String month,
    String? classId,
    String className = '',
    double? manualFallbackAmount,
    String academicYear = '',
  }) async {
    final students = await StudentRemoteDataSourceImpl(
      supabaseService: supabaseService,
    ).getStudents();

    var structures = <FeeStructure>[];
    var structuresUnavailable = false;
    try {
      structures = await getFeeStructures();
    } on Phase6bSetupException {
      structuresUnavailable = true;
    }

    var concessionsByStudent = <String, List<StudentConcession>>{};
    var concessionsUnavailable = false;
    try {
      final concessions = await getConcessions();
      for (final concession in concessions) {
        if (!concession.isActive) continue;
        concessionsByStudent
            .putIfAbsent(concession.studentId, () => [])
            .add(concession);
      }
    } on Phase6bSetupException {
      concessionsUnavailable = true;
    }

    final voucherRows = await _client
        .from('fee_vouchers')
        .select('student_id, roll_number, month');
    final existing = existingVoucherKeys([
      for (final row in _rows(voucherRows))
        FeeVoucher(
          id: '',
          studentId: row['student_id']?.toString() ?? '',
          studentName: '',
          rollNumber: row['roll_number']?.toString() ?? '',
          month: row['month']?.toString() ?? '',
          totalAmount: 0,
          paidAmount: 0,
          status: FeeStatus.pending,
          dueDate: DateTime.now(),
        ),
    ]);

    final wantedClassName = className.trim().toLowerCase();
    final candidates = <GenerationCandidate>[];
    for (final student in students) {
      if (!student.isActive) continue;
      if (classId != null && classId.isNotEmpty) {
        final inClass = student.classId == classId ||
            (student.classId == null &&
                wantedClassName.isNotEmpty &&
                student.gradeOrDepartment.trim().toLowerCase() ==
                    wantedClassName);
        if (!inClass) continue;
      } else if (wantedClassName.isNotEmpty) {
        if (student.gradeOrDepartment.trim().toLowerCase() != wantedClassName) {
          continue;
        }
      }
      candidates.add(GenerationCandidate(
        studentId: student.id,
        studentName: student.fullName,
        rollNumber: student.rollNumber,
        classId: student.classId,
        gradeText: student.gradeOrDepartment,
      ));
    }

    final plan = planBulkGeneration(
      candidates: candidates,
      month: month,
      existingVoucherKeys: existing,
      structures: structures,
      concessionsByStudentId: concessionsByStudent,
      manualFallbackAmount: manualFallbackAmount,
      academicYear: academicYear,
    );

    return BulkGenerationPreview(
      plan: plan,
      structuresUnavailable: structuresUnavailable,
      concessionsUnavailable: concessionsUnavailable,
    );
  }

  /// Inserts the planned vouchers in one batch. Returns how many were
  /// created. Before phase6b SQL, discount/class columns do not
  /// exist: a plan with no discounts retries with those keys stripped
  /// (manual generation keeps working); a plan WITH discounts cannot
  /// be stored honestly, so it reports the setup step instead.
  Future<int> executeBulkGeneration({
    required GenerationPlan plan,
    required String month,
    required DateTime dueDate,
  }) async {
    if (plan.toCreate.isEmpty) return 0;

    Map<String, dynamic> payload(PlannedVoucher planned,
        {required bool withPhase6bColumns}) {
      final map = <String, dynamic>{
        'student_name': planned.student.studentName,
        'roll_number': planned.student.rollNumber,
        'month': month.trim(),
        'total_amount': planned.grossAmount,
        'paid_amount': 0,
        'status': FeeStatus.pending.name,
        'due_date': _dateOnly(dueDate),
        'payment_date': null,
      };
      if (isUuidValue(planned.student.studentId)) {
        map['student_id'] = planned.student.studentId;
      }
      if (withPhase6bColumns) {
        if (planned.discountAmount != 0) {
          map['discount_amount'] = planned.discountAmount;
        }
        if (planned.discountReason.trim().isNotEmpty) {
          map['discount_reason'] = planned.discountReason.trim();
        }
        if (planned.classId != null && isUuidValue(planned.classId!)) {
          map['class_id'] = planned.classId;
        }
      }
      return map;
    }

    final hasDiscounts = plan.toCreate.any((v) => v.discountAmount > 0);
    try {
      await _client.from('fee_vouchers').insert([
        for (final planned in plan.toCreate)
          payload(planned, withPhase6bColumns: true),
      ]);
    } catch (e) {
      if (!isPhase6SetupMissing(e) && !isPhase6bSetupMissing(e)) rethrow;
      if (hasDiscounts) throw const Phase6bSetupException();
      // No discounts to lose: retry without the Phase 6b columns.
      await _client.from('fee_vouchers').insert([
        for (final planned in plan.toCreate)
          payload(planned, withPhase6bColumns: false),
      ]);
    }
    // Phase 7c audit (fire-and-forget, silent pre-SQL).
    AuditLogger.log(
      AuditActions.vouchersBulkGenerated,
      'fee_voucher',
      summary: 'Generated ${plan.toCreate.length} fee voucher(s) '
          'for ${month.trim()}',
    );
    return plan.toCreate.length;
  }

  // -------------------------------------------------------------------------
  // Manual discount / late fine on a voucher
  // -------------------------------------------------------------------------

  Future<void> _updateVoucherMoney(
    FeeVoucher voucher, {
    required double discountAmount,
    required String? discountReason,
    required double lateFineAmount,
    required String? lateFineReason,
  }) =>
      _guard(() async {
        final payable = voucher.totalAmount - discountAmount + lateFineAmount;
        await _client.from('fee_vouchers').update({
          'discount_amount': discountAmount,
          'discount_reason': discountReason,
          'late_fine_amount': lateFineAmount,
          'late_fine_reason': lateFineReason,
          'status': voucherStatusFor(
            payableAmount: payable,
            paidAmount: voucher.paidAmount,
          ).name,
        }).eq('id', voucher.id);
      });

  /// Sets (or replaces) the manual discount. Validated against
  /// [maxManualDiscount] so payable never drops below already paid.
  Future<void> applyManualDiscount({
    required FeeVoucher voucher,
    required double discountAmount,
    required String reason,
  }) async {
    final max = maxManualDiscount(voucher);
    if (discountAmount < 0 || discountAmount > max) {
      throw UserFacingException(
        urduMessage:
            'رعایت زیادہ سے زیادہ ${max.toStringAsFixed(0)} ہو سکتی ہے۔',
        englishMessage:
            'Discount can be at most ${max.toStringAsFixed(0)} on this '
            'voucher (payable must stay at or above the amount paid).',
      );
    }
    await _updateVoucherMoney(
      voucher,
      discountAmount: roundMoney(discountAmount),
      discountReason: reason.trim().isEmpty ? null : reason.trim(),
      lateFineAmount: voucher.lateFineAmount,
      lateFineReason: voucher.lateFineReason,
    );
  }

  Future<void> applyLateFine({
    required FeeVoucher voucher,
    required double fineAmount,
    required String reason,
  }) =>
      _updateVoucherMoney(
        voucher,
        discountAmount: voucher.discountAmount,
        discountReason: voucher.discountReason,
        lateFineAmount: roundMoney(fineAmount),
        lateFineReason:
            reason.trim().isEmpty ? 'Late fine / تاخیر جرمانہ' : reason.trim(),
      );

  /// Waives (removes) the fine, keeping the waive reason on record.
  Future<void> waiveLateFine({
    required FeeVoucher voucher,
    required String reason,
  }) =>
      _updateVoucherMoney(
        voucher,
        discountAmount: voucher.discountAmount,
        discountReason: voucher.discountReason,
        lateFineAmount: 0,
        lateFineReason: 'Waived / معاف: ${reason.trim()}',
      );

  // -------------------------------------------------------------------------
  // Late-fine settings (institution_settings columns)
  // -------------------------------------------------------------------------

  Future<LateFineSettings> getLateFineSettings() => _guard(() async {
        final row = await _client
            .from('institution_settings')
            .select('late_fine_enabled, late_fine_amount, late_fine_grace_days')
            .limit(1)
            .maybeSingle();
        if (row == null) return const LateFineSettings();
        return LateFineSettings(
          enabled: row['late_fine_enabled'] as bool? ?? false,
          amount: (row['late_fine_amount'] as num?)?.toDouble() ?? 0,
          graceDays: (row['late_fine_grace_days'] as num?)?.toInt() ?? 0,
        );
      });

  Future<void> updateLateFineSettings(LateFineSettings settings) =>
      _guard(() async {
        final payload = {
          'late_fine_enabled': settings.enabled,
          'late_fine_amount': settings.amount,
          'late_fine_grace_days': settings.graceDays,
        };
        final existing = await _client
            .from('institution_settings')
            .select('id')
            .limit(1)
            .maybeSingle();
        if (existing?['id'] != null) {
          await _client
              .from('institution_settings')
              .update(payload)
              .eq('id', existing!['id']);
        } else {
          await _client.from('institution_settings').insert(payload);
        }
      });

  // -------------------------------------------------------------------------
  // Payment history + reversal
  // -------------------------------------------------------------------------

  /// Payment history, newest first. Filter by [voucherId] or by
  /// [studentId] (through the voucher link); unfiltered returns the
  /// latest 500 for the history screen's search.
  Future<List<FeePayment>> getPayments({
    String? voucherId,
    String? studentId,
  }) =>
      _guard(() async {
        var query = _client.from('fee_payments').select();
        if (voucherId != null && voucherId.isNotEmpty) {
          query = query.eq('voucher_id', voucherId);
        }
        final data = await query.order('paid_at', ascending: false).limit(500);
        final paymentRows = _rows(data);
        if (paymentRows.isEmpty) return const [];

        final voucherIds = {
          for (final row in paymentRows) row['voucher_id'].toString(),
        }.toList();
        final voucherData = await _client
            .from('fee_vouchers')
            .select('id, student_id, student_name, roll_number, month')
            .inFilter('id', voucherIds);
        final vouchers = {
          for (final row in _rows(voucherData)) row['id'].toString(): row,
        };

        final payments = <FeePayment>[];
        for (final row in paymentRows) {
          final voucher = vouchers[row['voucher_id'].toString()];
          if (studentId != null &&
              studentId.isNotEmpty &&
              voucher?['student_id']?.toString() != studentId) {
            continue;
          }
          payments.add(FeePayment.fromJson(
            row,
            studentName: voucher?['student_name']?.toString() ?? '',
            rollNumber: voucher?['roll_number']?.toString() ?? '',
            month: voucher?['month']?.toString() ?? '',
          ));
        }
        return payments;
      });

  /// Reverses a payment (admin-only in the UI; RLS lets finance staff
  /// update, so the app gate is the control). The payment row is
  /// marked reversed with [reason] (never deleted), the voucher's
  /// paid/status are recomputed, and a negative 'Tuition Fee' ledger
  /// entry keeps the cash log honest without double-counting in
  /// reports (fee income there comes from voucher paid_amount and
  /// 'Tuition Fee' ledger rows are excluded — see reports_aggregation).
  Future<void> reversePayment({
    required FeePayment payment,
    required String reason,
  }) =>
      _guard(() async {
        if (payment.isReversed) {
          throw const UserFacingException(
            urduMessage: 'یہ ادائیگی پہلے ہی واپس کی جا چکی ہے۔',
            englishMessage: 'This payment has already been reversed.',
          );
        }
        if (reason.trim().isEmpty) {
          throw const UserFacingException(
            urduMessage: 'واپسی کی وجہ لکھنا ضروری ہے۔',
            englishMessage: 'A reversal reason is required.',
          );
        }

        final voucherRow = await _client
            .from('fee_vouchers')
            .select()
            .eq('id', payment.voucherId)
            .maybeSingle();
        if (voucherRow == null) {
          throw Exception('Voucher for this payment was not found.');
        }
        final voucher = FeeVoucher(
          id: voucherRow['id'].toString(),
          studentId: voucherRow['student_id']?.toString() ?? '',
          studentName: voucherRow['student_name']?.toString() ?? '',
          rollNumber: voucherRow['roll_number']?.toString() ?? '',
          month: voucherRow['month']?.toString() ?? '',
          totalAmount: (voucherRow['total_amount'] as num?)?.toDouble() ?? 0,
          paidAmount: (voucherRow['paid_amount'] as num?)?.toDouble() ?? 0,
          status: FeeStatus.pending,
          dueDate:
              DateTime.tryParse(voucherRow['due_date']?.toString() ?? '') ??
                  DateTime.now(),
          discountAmount:
              (voucherRow['discount_amount'] as num?)?.toDouble() ?? 0,
          lateFineAmount:
              (voucherRow['late_fine_amount'] as num?)?.toDouble() ?? 0,
        );
        final recomputed = recomputeAfterReversal(
          voucher: voucher,
          reversedAmount: payment.amount,
        );

        await _client.from('fee_payments').update({
          'status': 'reversed',
          'reversal_reason': reason.trim(),
          'reversed_by': _client.auth.currentUser?.id,
          'reversed_at': DateTime.now().toIso8601String(),
        }).eq('id', payment.id);

        try {
          await _client.from('fee_vouchers').update({
            'paid_amount': recomputed.paidAmount,
            'status': recomputed.status.name,
            'payment_date':
                recomputed.paidAmount > 0 ? voucherRow['payment_date'] : null,
          }).eq('id', voucher.id);
        } catch (e) {
          // Best-effort rollback so history and voucher stay in sync.
          try {
            await _client.from('fee_payments').update({
              'status': 'active',
              'reversal_reason': null,
              'reversed_by': null,
              'reversed_at': null,
            }).eq('id', payment.id);
          } catch (_) {}
          rethrow;
        }

        await _client.from('financial_transactions').insert({
          'title': 'Fee Payment Reversal - ${voucher.studentName}',
          'category': 'Tuition Fee',
          'amount': -payment.amount,
          'type': 'income',
          'date': _dateOnly(DateTime.now()),
          'reference_number':
              'REV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
        });
        // Phase 7c audit (fire-and-forget, silent pre-SQL).
        AuditLogger.log(
          AuditActions.feePaymentReversed,
          'fee_payment',
          entityId: payment.id,
          summary: 'Reversed Rs ${payment.amount} fee payment for '
              '${voucher.studentName} (Roll ${voucher.rollNumber}): '
              '${reason.trim()}',
        );
      });

  // -------------------------------------------------------------------------
  // Donation funds + donations
  // -------------------------------------------------------------------------

  Future<List<DonationFund>> getFundsWithBalances() => _guard(() async {
        final fundRows = _rows(await _client
            .from('funds')
            .select()
            .order('name', ascending: true));
        final donations = await getDonations();
        final balances = fundBalances(donations);
        return [
          for (final row in fundRows)
            DonationFund.fromJson(
              row,
              balance: balances[row['id'].toString()]?.balance ?? 0,
              donationCount: balances[row['id'].toString()]?.count ?? 0,
            ),
        ];
      });

  Future<void> addFund({required String name, required FundType type}) =>
      _guard(() async {
        await _client.from('funds').insert({
          'name': name.trim(),
          'type': type.name,
          'is_active': true,
        });
      });

  Future<void> setFundActive(String id, bool isActive) => _guard(() async {
        await _client
            .from('funds')
            .update({'is_active': isActive}).eq('id', id);
      });

  Future<List<Donation>> getDonations({String? fundId}) => _guard(() async {
        var query = _client.from('donations').select();
        if (fundId != null && fundId.isNotEmpty) {
          query = query.eq('fund_id', fundId);
        }
        final data = await query
            .order('date', ascending: false)
            .order('created_at', ascending: false)
            .limit(1000);
        final fundRows = _rows(await _client.from('funds').select('id, name'));
        final fundNames = {
          for (final row in fundRows)
            row['id'].toString(): row['name']?.toString() ?? '',
        };
        return _rows(data)
            .map((row) => Donation.fromJson(
                  row,
                  fundName: fundNames[row['fund_id'].toString()] ?? '',
                ))
            .toList();
      });

  Future<Donation> addDonation({
    required DonationFund fund,
    required String? donorName,
    required double amount,
    required DateTime date,
    required PaymentMethod method,
    required String note,
  }) =>
      _guard(() async {
        final inserted = await _client
            .from('donations')
            .insert({
              'fund_id': fund.id,
              'donor_name': (donorName == null || donorName.trim().isEmpty)
                  ? null
                  : donorName.trim(),
              'amount': amount,
              'date': _dateOnly(date),
              'method': method.name,
              'note': note.trim().isEmpty ? null : note.trim(),
            })
            .select()
            .single();
        final donation = Donation.fromJson(
          Map<String, dynamic>.from(inserted),
          fundName: fund.name,
        );
        // Phase 7c audit (fire-and-forget, silent pre-SQL).
        AuditLogger.log(
          AuditActions.donationCreated,
          'donation',
          entityId: donation.id,
          summary: 'Recorded Rs $amount donation to ${fund.name}'
              '${donorName == null || donorName.trim().isEmpty ? '' : ' '
                  'from ${donorName.trim()}'} via ${method.name}',
        );
        return donation;
      });

  // -------------------------------------------------------------------------
  // Finance overview extras (never breaks the existing overview)
  // -------------------------------------------------------------------------

  Future<FinanceOverviewExtras> getOverviewExtras() async {
    try {
      final funds = await getFundsWithBalances();
      var payrollPaid = 0.0;
      try {
        final rows = _rows(await _client
            .from('payslips')
            .select('net_amount')
            .eq('status', 'paid'));
        payrollPaid = rows.fold<double>(0,
            (sum, row) => sum + ((row['net_amount'] as num?)?.toDouble() ?? 0));
      } catch (e) {
        if (!isPhase6bSetupMissing(e)) rethrow;
      }
      return FinanceOverviewExtras(
        funds: funds,
        donationsTotal:
            funds.fold<double>(0, (sum, fund) => sum + fund.balance),
        payrollPaidTotal: payrollPaid,
      );
    } on Phase6bSetupException {
      return const FinanceOverviewExtras(setupMissing: true);
    }
  }
}
