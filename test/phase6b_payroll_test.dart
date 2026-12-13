import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/core/export/payslip_pdf.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/payroll_management/domain/entities/payroll.dart';
import 'package:faiz_ul_kitab/features/payroll_management/domain/payroll_math.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';

SalaryAdvance advance({
  required String id,
  required double amount,
  double recovered = 0,
  required DateTime date,
}) =>
    SalaryAdvance(
      id: id,
      teacherId: 't1',
      amount: amount,
      recoveredAmount: recovered,
      date: date,
      createdAt: date,
    );

void main() {
  group('payroll math', () {
    test('absent deduction is basic/30 per day, rounded', () {
      expect(absentDeductionFor(basic: 30000, absentDays: 3), 3000);
      expect(absentDeductionFor(basic: 25000, absentDays: 1), 833);
      expect(absentDeductionFor(basic: 30000, absentDays: 0), 0);
      expect(absentDeductionFor(basic: 0, absentDays: 5), 0);
    });

    test('net pay composition and floor at zero', () {
      expect(
        payslipNet(
          basic: 30000,
          allowancesTotal: 5000,
          deductionsTotal: 1000,
          bonus: 2000,
          absentDeduction: 1000,
          advanceRecovery: 5000,
        ),
        30000,
      );
      expect(
        payslipNet(
          basic: 10000,
          allowancesTotal: 0,
          deductionsTotal: 20000,
        ),
        0,
      );
    });

    test('max advance recovery caps at available pay', () {
      expect(
        maxAdvanceRecovery(
          basic: 30000,
          allowancesTotal: 5000,
          deductionsTotal: 1000,
          bonus: 1000,
          absentDeduction: 5000,
        ),
        30000,
      );
      expect(
        maxAdvanceRecovery(
            basic: 5000, allowancesTotal: 0, deductionsTotal: 9000),
        0,
      );
    });
  });

  group('advance recovery allocation', () {
    final advances = [
      advance(id: 'new', amount: 8000, date: DateTime(2026, 11, 15)),
      advance(
          id: 'old',
          amount: 10000,
          recovered: 4000,
          date: DateTime(2026, 10, 1)),
      advance(id: 'mid', amount: 5000, date: DateTime(2026, 11, 1)),
      advance(
          id: 'done',
          amount: 3000,
          recovered: 3000,
          date: DateTime(2026, 9, 1)),
    ];

    test('oldest first, partial last, recovered advances skipped', () {
      final allocations =
          allocateAdvanceRecovery(advances: advances, cap: 12000);
      expect(allocations.map((a) => a.advanceId), ['old', 'mid', 'new']);
      expect(allocations.map((a) => a.amount), [6000, 5000, 1000]);
      expect(totalAllocated(allocations), 12000);
    });

    test('cap above outstanding allocates everything outstanding', () {
      final allocations =
          allocateAdvanceRecovery(advances: advances, cap: 999999);
      expect(totalAllocated(allocations), 6000 + 5000 + 8000);
    });

    test('zero cap allocates nothing', () {
      expect(allocateAdvanceRecovery(advances: advances, cap: 0), isEmpty);
    });

    test('outstanding total and status names', () {
      expect(outstandingAdvances(advances), 19000);
      expect(advanceStatusName(amount: 100, recoveredAmount: 0), 'outstanding');
      expect(advanceStatusName(amount: 100, recoveredAmount: 40), 'partial');
      expect(advanceStatusName(amount: 100, recoveredAmount: 100), 'recovered');
    });
  });

  group('month labels', () {
    test('display label and parse round-trip', () {
      expect(displayMonthLabel(DateTime(2026, 12, 14)), 'December 2026');
      expect(parseDisplayMonth('December 2026'), (year: 2026, month: 12));
      expect(parseDisplayMonth(' january 2027 '), (year: 2027, month: 1));
      expect(parseDisplayMonth('2026-12'), isNull);
      expect(parseDisplayMonth(''), isNull);
    });
  });

  group('entity parsing', () {
    test('salary profile with allowance/deduction rows', () {
      final profile = SalaryProfile.fromJson({
        'id': 'p1',
        'teacher_id': 't1',
        'basic': 30000,
        'allowances': [
          {'name': 'House Rent', 'amount': 5000},
          {'name': 'Travel', 'amount': 2000},
        ],
        'deductions': [
          {'name': 'Provident Fund', 'amount': 1000},
        ],
        'is_active': true,
      }, teacherName: 'Ustad Ahmad');
      expect(profile.allowancesTotal, 7000);
      expect(profile.deductionsTotal, 1000);
      expect(profile.teacherName, 'Ustad Ahmad');
    });

    test('payslip and advance parsing tolerate missing fields', () {
      final payslip = Payslip.fromJson({
        'id': 's1',
        'run_id': 'r1',
        'teacher_id': 't1',
        'basic': 30000,
        'net_amount': 28000,
        'status': 'paid',
        'paid_at': '2026-12-31T10:00:00Z',
      });
      expect(payslip.isPaid, isTrue);
      expect(payslip.allowances, isEmpty);

      final adv = SalaryAdvance.fromJson({
        'id': 'a1',
        'teacher_id': 't1',
        'amount': 10000,
        'recovered_amount': 2500,
        'date': '2026-12-01',
      });
      expect(adv.outstanding, 7500);
      expect(adv.status, AdvanceStatus.partial);
    });

    test('amount rows json round-trip and tolerant parsing', () {
      const rows = [
        AmountRow(name: 'Tuition', amount: 3000),
        AmountRow(name: 'Exam', amount: 500),
      ];
      expect(AmountRow.listFromJson(AmountRow.listToJson(rows)), rows);
      expect(AmountRow.listFromJson(null), isEmpty);
      expect(AmountRow.listFromJson('junk'), isEmpty);
      expect(
        AmountRow.listFromJson([
          {'name': 'X', 'amount': '750'},
          'bad-row',
        ]).single.amount,
        750,
      );
    });
  });

  test('payslip PDF builds with earnings/deductions/net', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await buildPayslipPdf(
      const Payslip(
        id: 's1',
        runId: 'r1',
        teacherId: 't1',
        teacherName: 'Ustad Ahmad / استاد احمد',
        employeeId: 'EMP-1',
        designation: 'Hifz Teacher',
        basic: 30000,
        allowances: [AmountRow(name: 'House Rent', amount: 5000)],
        deductions: [AmountRow(name: 'Provident Fund', amount: 1000)],
        allowancesTotal: 5000,
        deductionsTotal: 1000,
        advanceRecovery: 5000,
        absentDays: 2,
        absentDeduction: 2000,
        bonus: 1000,
        netAmount: 28000,
        isPaid: true,
      ),
      'December 2026',
      defaultInstitutionSettings,
    );
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
