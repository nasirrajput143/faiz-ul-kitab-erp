import 'package:faiz_ul_kitab/features/reports_management/data/models/report_item_model.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

/// Pure computation of report items from raw Supabase rows.
///
/// Kept free of Supabase/Flutter imports so it can be unit-tested with
/// plain row maps. The remote datasource only fetches rows and calls this.
///
/// Definitions (Phase 2) — empty tables honestly produce zero metrics:
/// - Financial: fee collected is the all-time sum of voucher
///   `paid_amount` (plus this month's slice by `payment_date`);
///   outstanding is the sum of positive payable - paid, where
///   payable = total_amount - discount_amount + late_fine_amount
///   (Phase 6b columns; absent values count as 0);
///   expenses are the all-time sum of `financial_transactions` with
///   type 'expense'; other income is type 'income' excluding category
///   'Tuition Fee' (fee receipts are logged as such by the finance
///   module, so counting them again would double-count);
///   net = fee collected + other income - expenses.
/// - Phase 6b: donations/fund balances are shown SEPARATELY and are
///   never added to income or net (donations are not
///   financial_transactions). Paid payslips are shown as a derived
///   payroll expense with a separate net-after-payroll line; they
///   are not copied into the ledger, so salary must not also be
///   entered as a ledger expense.
/// - Attendance: rows are the current month's `attendance_records`
///   (the datasource fetches that range). Percentages are
///   `present / marked * 100` for today and for the month, split by
///   type ('student' vs 'staff'/'teacher'); only status 'present'
///   counts as present. 0% when nothing was marked.
/// - Academic/Hifz: hifz students are active students with
///   `is_hifz_student == true`; completions are distinct students with a
///   record at `current_para >= 30` (this month, and all-time); average
///   para is the mean of each student's latest record `current_para`.
/// - Faculty: teacher counts overall, by `status`, and by `department`.
List<ReportItemModel> buildReports({
  required List<Map<String, dynamic>> students,
  required List<Map<String, dynamic>> teachers,
  required List<Map<String, dynamic>> attendanceThisMonth,
  required List<Map<String, dynamic>> feeVouchers,
  required List<Map<String, dynamic>> financialTransactions,
  required List<Map<String, dynamic>> hifzRecords,
  required DateTime now,
  List<Map<String, dynamic>> funds = const [],
  List<Map<String, dynamic>> donations = const [],
  List<Map<String, dynamic>> payslips = const [],
}) {
  return [
    _financialReport(
      feeVouchers,
      financialTransactions,
      now,
      funds: funds,
      donations: donations,
      payslips: payslips,
    ),
    _attendanceReport(attendanceThisMonth, now),
    _academicReport(students, hifzRecords, now),
    _facultyReport(teachers, now),
  ];
}

ReportItemModel _financialReport(
  List<Map<String, dynamic>> feeVouchers,
  List<Map<String, dynamic>> financialTransactions,
  DateTime now, {
  List<Map<String, dynamic>> funds = const [],
  List<Map<String, dynamic>> donations = const [],
  List<Map<String, dynamic>> payslips = const [],
}) {
  var feeCollectedTotal = 0.0;
  var feeCollectedThisMonth = 0.0;
  var outstanding = 0.0;
  for (final voucher in feeVouchers) {
    final payable = _number(voucher['total_amount']) -
        _number(voucher['discount_amount']) +
        _number(voucher['late_fine_amount']);
    final paid = _number(voucher['paid_amount']);
    feeCollectedTotal += paid;
    if (payable - paid > 0) outstanding += payable - paid;
    final paymentDate = _date(voucher['payment_date']);
    if (paymentDate != null && _isSameMonth(paymentDate, now)) {
      feeCollectedThisMonth += paid;
    }
  }

  var otherIncome = 0.0;
  var expenses = 0.0;
  for (final transaction in financialTransactions) {
    final amount = _number(transaction['amount']);
    if (_string(transaction['type']).trim().toLowerCase() == 'expense') {
      expenses += amount;
    } else if (_string(transaction['category']).trim().toLowerCase() !=
        'tuition fee') {
      // Fee receipts are already counted via fee_vouchers.paid_amount.
      otherIncome += amount;
    }
  }

  final net = feeCollectedTotal + otherIncome - expenses;

  // Phase 6b: fund balances + payroll paid, reported separately.
  final balanceByFundId = <String, double>{};
  var donationsTotal = 0.0;
  for (final donation in donations) {
    final amount = _number(donation['amount']);
    donationsTotal += amount;
    final fundId = _string(donation['fund_id']);
    balanceByFundId[fundId] = (balanceByFundId[fundId] ?? 0) + amount;
  }
  final fundBalanceLines = <String>[
    for (final fund in funds)
      '${_string(fund['name'])}: '
          '${_money(balanceByFundId[_string(fund['id'])] ?? 0)}',
  ];
  var payrollPaid = 0.0;
  for (final payslip in payslips) {
    if (_string(payslip['status']).trim().toLowerCase() == 'paid') {
      payrollPaid += _number(payslip['net_amount']);
    }
  }

  return ReportItemModel(
    id: 'report_financial',
    title: 'Financial Report',
    description:
        'Fee collections, outstanding dues, income and expenses from live records.',
    category: ReportCategory.financial,
    generatedDate: now,
    summaryMetrics: {
      'Fee Collected (Total)': _money(feeCollectedTotal),
      'Fee Collected (This Month)': _money(feeCollectedThisMonth),
      'Outstanding Dues': _money(outstanding),
      'Other Income': _money(otherIncome),
      'Expenses': _money(expenses),
      'Net (Fees + Other Income - Expenses)': _money(net),
      if (funds.isNotEmpty || donations.isNotEmpty) ...{
        'Donations Received (separate from income)': _money(donationsTotal),
        'Fund Balances':
            fundBalanceLines.isEmpty ? 'None' : fundBalanceLines.join(', '),
      },
      if (payslips.isNotEmpty) ...{
        'Payroll Paid (from payslips)': _money(payrollPaid),
        'Net After Payroll': _money(net - payrollPaid),
      },
    },
  );
}

ReportItemModel _attendanceReport(
  List<Map<String, dynamic>> attendanceThisMonth,
  DateTime now,
) {
  double percentage({required bool staff, required bool todayOnly}) {
    var marked = 0;
    var present = 0;
    for (final row in attendanceThisMonth) {
      final type = _string(row['type']).trim().toLowerCase();
      if ((type == 'staff' || type == 'teacher') != staff) continue;
      if (todayOnly) {
        final date = _date(row['date']);
        if (date == null || !_isSameDay(date, now)) continue;
      }
      marked++;
      if (_string(row['status']).trim().toLowerCase() == 'present') {
        present++;
      }
    }
    if (marked == 0) return 0;
    return present / marked * 100;
  }

  int statusCount(String status) => attendanceThisMonth
      .where((row) =>
          _string(row['type']).trim().toLowerCase() == 'student' &&
          _string(row['status']).trim().toLowerCase() == status)
      .length;

  return ReportItemModel(
    id: 'report_attendance',
    title: 'Attendance Report',
    description:
        'Student and staff attendance for today and the current month.',
    category: ReportCategory.attendance,
    generatedDate: now,
    summaryMetrics: {
      'Student Attendance (Today)':
          _percent(percentage(staff: false, todayOnly: true)),
      'Staff Attendance (Today)':
          _percent(percentage(staff: true, todayOnly: true)),
      'Student Attendance (This Month)':
          _percent(percentage(staff: false, todayOnly: false)),
      'Staff Attendance (This Month)':
          _percent(percentage(staff: true, todayOnly: false)),
      'Student Absences (This Month)': '${statusCount('absent')}',
      'Student Late (This Month)': '${statusCount('late')}',
      'Student Leave (This Month)': '${statusCount('leave')}',
    },
  );
}

ReportItemModel _academicReport(
  List<Map<String, dynamic>> students,
  List<Map<String, dynamic>> hifzRecords,
  DateTime now,
) {
  // Same count rules as the dashboard / StudentModel: null is_active
  // counts as active; hifz by flag or grade/department text.
  final hifzStudents = students.where((s) {
    if (s['is_active'] == false) return false;
    if (s['is_hifz_student'] == true) return true;
    final grade = _string(s['grade_or_department']).trim().toLowerCase();
    return grade.contains('hifz') || grade.contains('حفظ');
  }).length;

  final completedThisMonth = <String>{};
  final completedTotal = <String>{};
  final latestParaByStudent = <String, (DateTime, double)>{};
  for (final record in hifzRecords) {
    final key = _studentKey(record);
    final para = _number(record['current_para']);
    final recordDate = _date(record['record_date']);
    if (para >= 30) {
      completedTotal.add(key);
      if (recordDate != null && _isSameMonth(recordDate, now)) {
        completedThisMonth.add(key);
      }
    }
    final date = recordDate ?? DateTime.fromMillisecondsSinceEpoch(0);
    final existing = latestParaByStudent[key];
    if (existing == null || !date.isBefore(existing.$1)) {
      latestParaByStudent[key] = (date, para);
    }
  }

  final averagePara = latestParaByStudent.isEmpty
      ? 0.0
      : latestParaByStudent.values.fold<double>(0, (sum, e) => sum + e.$2) /
          latestParaByStudent.length;

  return ReportItemModel(
    id: 'report_academic',
    title: 'Hifz Academic Report',
    description:
        'Hifz enrolment, Para progress and completions from live records.',
    category: ReportCategory.academic,
    generatedDate: now,
    summaryMetrics: {
      'Active Hifz Students': '$hifzStudents',
      'Hifz Completions (This Month)': '${completedThisMonth.length}',
      'Hifz Completions (Total)': '${completedTotal.length}',
      'Average Current Para': averagePara.toStringAsFixed(1),
      'Students With Hifz Records': '${latestParaByStudent.length}',
    },
  );
}

ReportItemModel _facultyReport(
  List<Map<String, dynamic>> teachers,
  DateTime now,
) {
  final byStatus = <String, int>{};
  final byDepartment = <String, int>{};
  var active = 0;
  for (final teacher in teachers) {
    final status = _string(teacher['status']).trim();
    final statusKey = status.isEmpty ? 'Not set' : status;
    byStatus[statusKey] = (byStatus[statusKey] ?? 0) + 1;
    if (status.isEmpty || status.toLowerCase() == 'active') active++;

    final department = _string(teacher['department']).trim();
    final departmentKey = department.isEmpty ? 'Not set' : department;
    byDepartment[departmentKey] = (byDepartment[departmentKey] ?? 0) + 1;
  }

  String breakdown(Map<String, int> counts) {
    if (counts.isEmpty) return 'None';
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.map((e) => '${e.key}: ${e.value}').join(', ');
  }

  return ReportItemModel(
    id: 'report_faculty',
    title: 'Faculty Report',
    description: 'Teacher strength by status and department.',
    category: ReportCategory.faculty,
    generatedDate: now,
    summaryMetrics: {
      'Total Teachers': '${teachers.length}',
      'Active Teachers': '$active',
      'By Status': breakdown(byStatus),
      'By Department': breakdown(byDepartment),
    },
  );
}

String _studentKey(Map<String, dynamic> record) {
  final id = _string(record['student_id']).trim();
  if (id.isNotEmpty) return id;
  final roll = _string(record['roll_number']).trim();
  if (roll.isNotEmpty) return 'roll:$roll';
  return 'name:${_string(record['student_name']).trim()}';
}

String _string(Object? value) => value?.toString() ?? '';

double _number(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? 0;
  return 0;
}

DateTime? _date(Object? value) {
  if (value is DateTime) return value;
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value.trim());
  }
  return null;
}

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool _isSameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;

String _percent(double value) => '${value.toStringAsFixed(1)}%';

/// `PKR 1,250,000` style formatting without an intl dependency.
String _money(double value) {
  final rounded = value.round();
  final sign = rounded < 0 ? '-' : '';
  final digits = rounded.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return 'PKR $sign$buffer';
}
