import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/export/csv_export.dart';
import 'package:faiz_ul_kitab/core/export/donation_receipt_pdf.dart';
import 'package:faiz_ul_kitab/core/export/fee_receipt_pdf.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/finance_math.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_depth_widgets.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/reports_aggregation.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';

FeeVoucher voucher({
  String id = 'v1',
  String studentId = 's1',
  String roll = 'FK-1',
  String month = 'December 2026',
  double total = 5000,
  double paid = 0,
  double discount = 0,
  double fine = 0,
  DateTime? due,
}) =>
    FeeVoucher(
      id: id,
      studentId: studentId,
      studentName: 'Student $id',
      rollNumber: roll,
      month: month,
      totalAmount: total,
      paidAmount: paid,
      status: FeeStatus.pending,
      dueDate: due ?? DateTime(2026, 12, 10),
      discountAmount: discount,
      lateFineAmount: fine,
    );

StudentConcession concession({
  ConcessionMode mode = ConcessionMode.percent,
  double value = 10,
  bool active = true,
  ConcessionType type = ConcessionType.sibling,
}) =>
    StudentConcession(
      id: 'c$value$mode',
      studentId: 's1',
      type: type,
      mode: mode,
      value: value,
      isActive: active,
    );

void main() {
  group('voucher money meaning', () {
    test('payable = total - discount + fine; remaining clamps at 0', () {
      final v = voucher(total: 5000, discount: 500, fine: 200, paid: 1000);
      expect(v.payableAmount, 4700);
      expect(v.remainingAmount, 3700);
      final overpaid = voucher(total: 5000, discount: 1000, paid: 4500);
      expect(overpaid.remainingAmount, 0);
    });

    test('model parses Phase 6b columns and tolerates pre-SQL rows', () {
      final parsed = FeeVoucherModel.fromJson({
        'id': 'v1',
        'student_id': 's1',
        'student_name': 'A',
        'roll_number': '1',
        'month': 'December 2026',
        'total_amount': 5000,
        'paid_amount': 0,
        'status': 'pending',
        'due_date': '2026-12-10',
        'discount_amount': 500,
        'discount_reason': 'Sibling',
        'late_fine_amount': 200,
        'class_id': 'class-1',
      });
      expect(parsed.discountAmount, 500);
      expect(parsed.lateFineAmount, 200);
      expect(parsed.classId, 'class-1');

      final legacy = FeeVoucherModel.fromJson({
        'id': 'v2',
        'total_amount': 3000,
        'paid_amount': 0,
        'due_date': '2026-12-10',
      });
      expect(legacy.discountAmount, 0);
      expect(legacy.payableAmount, 3000);
    });

    test('supabase payload omits Phase 6b columns when unset (pre-SQL)', () {
      final plain = FeeVoucherModel(
        id: '',
        studentId: '',
        studentName: 'A',
        rollNumber: '1',
        month: 'December 2026',
        totalAmount: 5000,
        paidAmount: 0,
        status: FeeStatus.pending,
        dueDate: DateTime(2026, 12, 10),
      ).toSupabaseJson();
      expect(plain.containsKey('discount_amount'), isFalse);
      expect(plain.containsKey('late_fine_amount'), isFalse);
      expect(plain.containsKey('class_id'), isFalse);

      const uuid = '123e4567-e89b-12d3-a456-426614174000';
      final withDiscount = FeeVoucherModel(
        id: '',
        studentId: uuid,
        studentName: 'A',
        rollNumber: '1',
        month: 'December 2026',
        totalAmount: 5000,
        paidAmount: 0,
        status: FeeStatus.pending,
        dueDate: DateTime(2026, 12, 10),
        discountAmount: 500,
        discountReason: 'Sibling 10%',
        classId: uuid,
      ).toSupabaseJson();
      expect(withDiscount['discount_amount'], 500);
      expect(withDiscount['class_id'], uuid);
    });
  });

  group('concession math', () {
    test('percent and fixed, capped at gross', () {
      expect(
        concessionDiscount(
            grossAmount: 5000, mode: ConcessionMode.percent, value: 10),
        500,
      );
      expect(
        concessionDiscount(
            grossAmount: 5000, mode: ConcessionMode.fixed, value: 750),
        750,
      );
      expect(
        concessionDiscount(
            grossAmount: 5000, mode: ConcessionMode.fixed, value: 9000),
        5000,
      );
      expect(
        concessionDiscount(
            grossAmount: 5000, mode: ConcessionMode.percent, value: 150),
        5000,
      );
    });

    test('active concessions stack additively, inactive ignored', () {
      final total = totalConcessionDiscount(5000, [
        concession(value: 10), // 500
        concession(mode: ConcessionMode.fixed, value: 300),
        concession(value: 50, active: false),
      ]);
      expect(total, 800);
      expect(
        totalConcessionDiscount(1000, [
          concession(value: 80),
          concession(mode: ConcessionMode.fixed, value: 500),
        ]),
        1000,
      );
    });

    test('fee heads sum becomes the monthly amount', () {
      expect(
        resolveMonthlyAmount(monthlyAmount: 9999, heads: const [
          AmountRow(name: 'Tuition', amount: 3000),
          AmountRow(name: 'Exam', amount: 500),
        ]),
        3500,
      );
      expect(resolveMonthlyAmount(monthlyAmount: 4000, heads: const []), 4000);
    });

    test('structure lookup: class id wins, grade text fallback, year', () {
      final structures = [
        const FeeStructure(
            id: 'a', classId: 'c1', className: 'Hifz', monthlyAmount: 3000),
        const FeeStructure(id: 'b', className: 'Nazra', monthlyAmount: 2000),
        const FeeStructure(
            id: 'c',
            className: 'Nazra',
            monthlyAmount: 2500,
            academicYear: '2026-27'),
        const FeeStructure(
            id: 'd', className: 'Nazra', monthlyAmount: 9999, isActive: false),
      ];
      expect(
        structureForStudent(structures: structures, classId: 'c1')?.id,
        'a',
      );
      expect(
        structureForStudent(structures: structures, gradeText: ' nazra ')?.id,
        'b',
      );
      expect(
        structureForStudent(
          structures: structures,
          gradeText: 'Nazra',
          academicYear: '2026-27',
        )?.id,
        'c',
      );
      expect(
        structureForStudent(structures: structures, gradeText: 'Dars'),
        isNull,
      );
    });
  });

  group('bulk generation planning', () {
    GenerationCandidate candidate(String id, String roll,
            {String grade = 'Nazra', String? classId}) =>
        GenerationCandidate(
          studentId: id,
          studentName: 'Student $id',
          rollNumber: roll,
          gradeText: grade,
          classId: classId,
        );

    test('creates from structure, applies concessions, skips duplicates', () {
      final plan = planBulkGeneration(
        candidates: [
          candidate('s1', 'FK-1'),
          candidate('s2', 'FK-2'),
          candidate('s3', 'FK-3', grade: 'Hifz'),
        ],
        month: 'December 2026',
        existingVoucherKeys: existingVoucherKeys([
          voucher(studentId: 's2', roll: 'FK-2', month: ' december  2026 '),
        ]),
        structures: const [
          FeeStructure(id: 'n', className: 'Nazra', monthlyAmount: 2000),
          FeeStructure(id: 'h', className: 'Hifz', monthlyAmount: 3000),
        ],
        concessionsByStudentId: {
          's1': [concession(value: 25)],
        },
      );
      expect(plan.toCreate.length, 2);
      expect(plan.skippedDuplicates.single.studentId, 's2');
      final s1 = plan.toCreate.firstWhere((v) => v.student.studentId == 's1');
      expect(s1.grossAmount, 2000);
      expect(s1.discountAmount, 500);
      expect(s1.payableAmount, 1500);
      expect(s1.discountReason, contains('Sibling'));
      expect(plan.totalPayable, 1500 + 3000);
    });

    test('duplicate detected by roll number for legacy vouchers', () {
      final plan = planBulkGeneration(
        candidates: [candidate('s9', 'fk-7')],
        month: 'December 2026',
        existingVoucherKeys: existingVoucherKeys([
          voucher(studentId: '', roll: 'FK-7'),
        ]),
        structures: const [],
        concessionsByStudentId: const {},
        manualFallbackAmount: 1000,
      );
      expect(plan.toCreate, isEmpty);
      expect(plan.skippedDuplicates.length, 1);
    });

    test('manual fallback amount; no amount skipped; same student twice', () {
      final plan = planBulkGeneration(
        candidates: [
          candidate('s1', 'FK-1', grade: 'Unknown'),
          candidate('s1', 'FK-1', grade: 'Unknown'),
          candidate('s2', 'FK-2', grade: 'Unknown'),
        ],
        month: 'December 2026',
        existingVoucherKeys: const {},
        structures: const [],
        concessionsByStudentId: const {},
      );
      // No structure and no manual amount: both unique students skip,
      // the repeated student counts as a duplicate.
      expect(plan.toCreate, isEmpty);
      expect(plan.skippedNoAmount.length, 2);
      expect(plan.skippedDuplicates.length, 1);

      final withManual = planBulkGeneration(
        candidates: [candidate('s1', 'FK-1', grade: 'Unknown')],
        month: 'December 2026',
        existingVoucherKeys: const {},
        structures: const [],
        concessionsByStudentId: const {},
        manualFallbackAmount: 1500,
      );
      expect(withManual.toCreate.single.grossAmount, 1500);
    });

    test('other month does not block generation', () {
      final plan = planBulkGeneration(
        candidates: [candidate('s1', 'FK-1')],
        month: 'January 2027',
        existingVoucherKeys: existingVoucherKeys([voucher()]),
        structures: const [
          FeeStructure(id: 'n', className: 'Nazra', monthlyAmount: 2000),
        ],
        concessionsByStudentId: const {},
      );
      expect(plan.toCreate.length, 1);
    });
  });

  group('late fine', () {
    const settings = LateFineSettings(enabled: true, amount: 200, graceDays: 5);
    final today = DateTime(2026, 12, 20);

    test('due only when enabled, balance left, past grace', () {
      expect(
        lateFineDue(
            voucher: voucher(due: DateTime(2026, 12, 10)),
            settings: settings,
            today: today),
        200,
      );
      // Within grace (5 days overdue, grace 5).
      expect(
        lateFineDue(
            voucher: voucher(due: DateTime(2026, 12, 15)),
            settings: settings,
            today: today),
        0,
      );
      // Fully paid.
      expect(
        lateFineDue(
            voucher: voucher(due: DateTime(2026, 12, 1), paid: 5000),
            settings: settings,
            today: today),
        0,
      );
      // Disabled (the default) never fines.
      expect(
        lateFineDue(
            voucher: voucher(due: DateTime(2026, 12, 1)),
            settings: const LateFineSettings(),
            today: today),
        0,
      );
    });

    test('needs applying only when not already applied', () {
      expect(
        fineNeedsApplying(
            voucher: voucher(due: DateTime(2026, 12, 1)),
            settings: settings,
            today: today),
        isTrue,
      );
      expect(
        fineNeedsApplying(
            voucher: voucher(due: DateTime(2026, 12, 1), fine: 200),
            settings: settings,
            today: today),
        isFalse,
      );
    });
  });

  group('dues ageing', () {
    final today = DateTime(2026, 12, 31);
    FeeVoucher dueDaysAgo(int days, double remaining,
            {String id = 'v', String studentId = 's', String roll = 'R'}) =>
        voucher(
          id: id,
          studentId: studentId,
          roll: roll,
          total: remaining,
          due: today.subtract(Duration(days: days)),
        );

    test('bucket boundaries', () {
      expect(ageingBucketFor(0), AgeingBucket.current);
      expect(ageingBucketFor(1), AgeingBucket.days1To30);
      expect(ageingBucketFor(30), AgeingBucket.days1To30);
      expect(ageingBucketFor(31), AgeingBucket.days31To60);
      expect(ageingBucketFor(60), AgeingBucket.days31To60);
      expect(ageingBucketFor(61), AgeingBucket.days60Plus);
    });

    test('totals per bucket and per student, paid vouchers excluded', () {
      final ageing = buildDuesAgeing([
        dueDaysAgo(0, 1000, id: 'a', studentId: 's1', roll: 'FK-1'),
        dueDaysAgo(10, 2000, id: 'b', studentId: 's1', roll: 'FK-1'),
        dueDaysAgo(45, 3000, id: 'c', studentId: 's2', roll: 'FK-2'),
        dueDaysAgo(90, 4000, id: 'd', studentId: '', roll: 'FK-3'),
        voucher(id: 'e', studentId: 's3', roll: 'FK-4', paid: 5000),
      ], today);
      expect(ageing.totalsByBucket[AgeingBucket.current], 1000);
      expect(ageing.totalsByBucket[AgeingBucket.days1To30], 2000);
      expect(ageing.totalsByBucket[AgeingBucket.days31To60], 3000);
      expect(ageing.totalsByBucket[AgeingBucket.days60Plus], 4000);
      expect(ageing.grandTotal, 10000);
      expect(ageing.students.length, 3);
      // Highest dues first: legacy roll-only student with 4000.
      expect(ageing.students.first.rollNumber, 'FK-3');
      final s1 = ageing.students.firstWhere((s) => s.studentId == 's1');
      expect(s1.totalDue, 3000);
      expect(s1.vouchers.length, 2);
    });
  });

  group('payment reversal recompute', () {
    test('partial -> pending, paid -> partial, clamps at zero', () {
      final partial = voucher(total: 5000, discount: 500, paid: 2000);
      var result =
          recomputeAfterReversal(voucher: partial, reversedAmount: 2000);
      expect(result.paidAmount, 0);
      expect(result.status, FeeStatus.pending);

      final paid = voucher(total: 5000, paid: 5000);
      result = recomputeAfterReversal(voucher: paid, reversedAmount: 1500);
      expect(result.paidAmount, 3500);
      expect(result.status, FeeStatus.partial);

      result = recomputeAfterReversal(voucher: paid, reversedAmount: 9000);
      expect(result.paidAmount, 0);
    });

    test('max manual discount keeps payable >= paid', () {
      expect(
        maxManualDiscount(voucher(total: 5000, fine: 200, paid: 1000)),
        4200,
      );
      expect(maxManualDiscount(voucher(total: 5000, paid: 5000)), 0);
    });

    test('local collection respects discounted payable (overpayment)',
        () async {
      final local = FinanceLocalDataSourceImpl(initialVouchers: [
        FeeVoucherModel(
          id: 'v1',
          studentId: 's1',
          studentName: 'A',
          rollNumber: 'FK-1',
          month: 'December 2026',
          totalAmount: 5000,
          paidAmount: 0,
          status: FeeStatus.pending,
          dueDate: DateTime(2026, 12, 10),
          discountAmount: 1000,
        ),
      ]);
      final result =
          await local.submitFeePayment('v1', 4000, method: PaymentMethod.bank);
      expect(result.historyRecorded, isTrue);
      final updated = (await local.getFeeVouchers()).single;
      expect(updated.status, FeeStatus.paid);
      expect(updated.discountAmount, 1000);
      expect(
        () => local.submitFeePayment('v1', 1),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('donation balances', () {
    test('balances grouped by fund', () {
      Donation donation(String fund, double amount) => Donation(
            id: 'd$fund$amount',
            fundId: fund,
            amount: amount,
            date: DateTime(2026, 12, 1),
          );
      final balances = fundBalances([
        donation('zakat', 10000),
        donation('zakat', 5000),
        donation('general', 2000),
      ]);
      expect(balances['zakat']?.balance, 15000);
      expect(balances['zakat']?.count, 2);
      expect(balances['general']?.balance, 2000);
      expect(balances['building'], isNull);
    });

    test('anonymous donor label', () {
      final anonymous = Donation(
        id: 'd1',
        fundId: 'f1',
        amount: 100,
        date: DateTime(2026, 12, 1),
      );
      expect(anonymous.isAnonymous, isTrue);
      expect(anonymous.donorLabel, contains('Anonymous'));
    });
  });

  group('setup detection', () {
    test('Phase 6b missing objects are detected', () {
      expect(
        isPhase6bSetupMissing(const PostgrestException(
          message: "Could not find the table 'public.fee_payments' in "
              'the schema cache',
          code: 'PGRST205',
        )),
        isTrue,
      );
      expect(
        isPhase6bSetupMissing(const PostgrestException(
          message: 'column fee_vouchers.discount_amount does not exist',
          code: '42703',
        )),
        isTrue,
      );
      expect(
        isPhase6bSetupMissing(const Phase6bSetupException()),
        isTrue,
      );
    });

    test('Phase 6a missing and RLS denials are NOT Phase 6b setup', () {
      expect(
        isPhase6bSetupMissing(const PostgrestException(
          message: "Could not find the table 'public.classes' in the "
              'schema cache',
          code: 'PGRST205',
        )),
        isFalse,
      );
      expect(
        isPhase6bSetupMissing(const PostgrestException(
          message: 'permission denied for table fee_payments',
          code: '42501',
        )),
        isFalse,
      );
      expect(isPhase6bSetupMissing(null), isFalse);
    });

    test('setup message names the SQL file in Urdu and English', () {
      expect(phase6bSetupUrdu, contains('phase6b_finance.sql'));
      expect(phase6bSetupEnglish, contains('phase6b_finance.sql'));
      expect(phase6bPaymentFallbackUrdu, contains('phase6b_finance.sql'));
    });
  });

  group('reports integration', () {
    test('donations separate from net; payroll separate line', () {
      final reports = buildReports(
        students: const [],
        teachers: const [],
        attendanceThisMonth: const [],
        feeVouchers: [
          {
            'total_amount': 5000,
            'discount_amount': 500,
            'late_fine_amount': 200,
            'paid_amount': 4700,
            'payment_date': '2026-12-05',
          },
          {
            'total_amount': 3000,
            'paid_amount': 1000,
            'payment_date': '2026-12-06',
          },
        ],
        financialTransactions: [
          {'amount': 4700, 'type': 'income', 'category': 'Tuition Fee'},
          {'amount': 1000, 'type': 'expense', 'category': 'Utilities'},
        ],
        hifzRecords: const [],
        now: DateTime(2026, 12, 31),
        funds: [
          {'id': 'f1', 'name': 'Zakat Fund'},
          {'id': 'f2', 'name': 'General Fund'},
        ],
        donations: [
          {'fund_id': 'f1', 'amount': 10000},
          {'fund_id': 'f2', 'amount': 2000},
        ],
        payslips: [
          {'net_amount': 30000, 'status': 'paid'},
          {'net_amount': 25000, 'status': 'pending'},
        ],
      );
      final metrics = reports.first.summaryMetrics;
      // Outstanding: voucher1 payable 4700 paid in full; voucher2 2000.
      expect(metrics['Outstanding Dues'], 'PKR 2,000');
      // Net excludes donations: 5700 fees - 1000 expenses.
      expect(metrics['Net (Fees + Other Income - Expenses)'], 'PKR 4,700');
      expect(
          metrics['Donations Received (separate from income)'], 'PKR 12,000');
      expect(metrics['Fund Balances'], contains('Zakat Fund: PKR 10,000'));
      expect(metrics['Payroll Paid (from payslips)'], 'PKR 30,000');
      expect(metrics['Net After Payroll'], 'PKR -25,300');
    });
  });

  group('exports', () {
    test('csv includes discount/fine/payable columns', () {
      final csv = feeVouchersToCsv([
        voucher(total: 5000, discount: 500, fine: 200, paid: 1000),
      ]);
      expect(csv, contains('Discount'));
      expect(csv, contains('Late Fine'));
      expect(csv, contains('Payable Amount'));
      expect(csv, contains('4700.00'));
      expect(csv, contains('3700.00'));
    });

    test('fee receipt PDF builds with discount and fine', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final bytes = await buildFeeReceiptPdf(
        voucher(total: 5000, discount: 500, fine: 200, paid: 4700),
        defaultInstitutionSettings,
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('donation receipt PDF builds (anonymous, Urdu fund)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final bytes = await buildDonationReceiptPdf(
        Donation(
          id: '123e4567-e89b-12d3-a456-426614174000',
          fundId: 'f1',
          fundName: 'Zakat Fund / زکوٰۃ',
          amount: 10000,
          date: DateTime(2026, 12, 1),
          method: PaymentMethod.bank,
        ),
        defaultInstitutionSettings,
      );
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  testWidgets('setup state widget names phase6b SQL', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Phase6bSetupState())),
    );
    expect(find.textContaining('phase6b_finance.sql'), findsWidgets);
  });
}
