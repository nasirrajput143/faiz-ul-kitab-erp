import 'package:faiz_ul_kitab/features/finance_management/domain/finance_math.dart'
    show roundMoney;
import 'package:faiz_ul_kitab/features/payroll_management/domain/entities/payroll.dart';

/// Pure Phase 6b payroll math. No Flutter/Supabase imports —
/// unit-tested directly (test/phase6b_payroll_test.dart).

/// Suggested absent deduction: basic / 30 per absent day, rounded.
/// Only applied when staff tick the opt-in checkbox on the payslip.
double absentDeductionFor({required double basic, required int absentDays}) {
  if (basic <= 0 || absentDays <= 0) return 0;
  return roundMoney(basic / 30 * absentDays);
}

/// Net pay, never below 0:
/// basic + allowances + bonus - deductions - absent - advance recovery.
double payslipNet({
  required double basic,
  required double allowancesTotal,
  required double deductionsTotal,
  double bonus = 0,
  double absentDeduction = 0,
  double advanceRecovery = 0,
}) {
  final net = basic +
      allowancesTotal +
      bonus -
      deductionsTotal -
      absentDeduction -
      advanceRecovery;
  return net > 0 ? roundMoney(net) : 0;
}

/// How much advance recovery a payslip can absorb without net going
/// below 0 (recovery is capped here; the rest stays outstanding).
double maxAdvanceRecovery({
  required double basic,
  required double allowancesTotal,
  required double deductionsTotal,
  double bonus = 0,
  double absentDeduction = 0,
}) {
  final available =
      basic + allowancesTotal + bonus - deductionsTotal - absentDeduction;
  return available > 0 ? roundMoney(available) : 0;
}

/// One slice of advance recovery taken from one advance row.
typedef AdvanceAllocation = ({String advanceId, double amount});

/// Allocates up to [cap] of recovery across [advances] OLDEST FIRST
/// (by date, then created_at, then id for stability). Only advances
/// with an outstanding balance participate. Pure: callers persist
/// recovered_amount += allocation on finalize.
List<AdvanceAllocation> allocateAdvanceRecovery({
  required List<SalaryAdvance> advances,
  required double cap,
}) {
  if (cap <= 0) return const [];
  final outstanding = advances.where((a) => a.outstanding > 0).toList()
    ..sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      final byCreated =
          (a.createdAt ?? a.date).compareTo(b.createdAt ?? b.date);
      if (byCreated != 0) return byCreated;
      return a.id.compareTo(b.id);
    });

  var remainingCap = roundMoney(cap);
  final allocations = <AdvanceAllocation>[];
  for (final advance in outstanding) {
    if (remainingCap <= 0) break;
    final take =
        advance.outstanding < remainingCap ? advance.outstanding : remainingCap;
    allocations.add((advanceId: advance.id, amount: roundMoney(take)));
    remainingCap = roundMoney(remainingCap - take);
  }
  return allocations;
}

double totalAllocated(List<AdvanceAllocation> allocations) =>
    allocations.fold<double>(0, (sum, a) => sum + a.amount);

/// Total outstanding advances for one teacher.
double outstandingAdvances(Iterable<SalaryAdvance> advances) =>
    advances.fold<double>(0, (sum, a) => sum + a.outstanding);

/// Status text stored in salary_advances.status after a recovery.
String advanceStatusName({
  required double amount,
  required double recoveredAmount,
}) {
  if (recoveredAmount >= amount) return 'recovered';
  if (recoveredAmount > 0) return 'partial';
  return 'outstanding';
}

/// Parses a display month ('December 2026') to (year, month), or
/// null. Used to fetch that month's teacher attendance for the
/// absent-days suggestion.
({int year, int month})? parseDisplayMonth(String month) {
  const names = [
    'january',
    'february',
    'march',
    'april',
    'may',
    'june',
    'july',
    'august',
    'september',
    'october',
    'november',
    'december',
  ];
  final parts = month.trim().toLowerCase().split(RegExp(r'\s+'));
  if (parts.length != 2) return null;
  final monthIndex = names.indexOf(parts[0]);
  final year = int.tryParse(parts[1]);
  if (monthIndex < 0 || year == null) return null;
  return (year: year, month: monthIndex + 1);
}

/// Display month label for [date], e.g. 'December 2026' — the same
/// format fee vouchers already use.
String displayMonthLabel(DateTime date) {
  const names = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${names[date.month - 1]} ${date.year}';
}
