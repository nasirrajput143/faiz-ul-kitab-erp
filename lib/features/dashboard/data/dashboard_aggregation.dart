import 'package:faiz_ul_kitab/features/dashboard/data/models/dashboard_stats_model.dart';

/// Pure aggregation of raw Supabase rows into [DashboardStatsModel].
///
/// Kept free of Supabase/Flutter imports so it can be unit-tested with
/// plain row maps. The remote datasource only fetches rows and calls this.
///
/// Definitions (Phase 2, count rules aligned with StudentModel in
/// v1.2.1):
/// - totalStudents: students not explicitly inactive
///   (`is_active != false`; a null from legacy rows counts as active,
///   exactly as StudentModel.fromJson treats it — the strict
///   `== true` check zeroed the dashboard for such rows while the
///   student list showed them Active).
/// - totalStaff: teachers whose `status` is empty/null or "Active"
///   (case-insensitive), matching the attendance roster's Active filter
///   without zeroing the count when status was never set.
/// - Attendance percentages: today's rows only (the datasource fetches
///   today; this function re-checks the date), `present / marked * 100`
///   per type. Attendance `type` values are 'student' and 'staff'
///   ('teacher' is also accepted as staff); `status` values are
///   present/absent/late/leave. Only 'present' counts as present.
///   0 when nothing was marked today.
/// - monthlyFeeCollected: sum of `paid_amount` for vouchers whose
///   `payment_date` falls in [now]'s month. Vouchers without a
///   payment_date are ignored here (they still count as outstanding).
/// - outstandingFees: sum of `total_amount - paid_amount` over all
///   vouchers where that difference is positive.
/// - hifzStudentsCount: active students flagged `is_hifz_student` OR
///   whose grade/department mentions hifz/حفظ (same rule as
///   StudentModel and the student-list Hifz filter).
/// - pendingLeaveCount: passed through from the datasource's
///   best-effort leave_applications count (0 when unavailable).
/// - hifzCompletionsThisMonth: distinct students with a hifz record at
///   `current_para >= 30` dated in [now]'s month.
/// - recentActivities: up to 5 newest real events (admissions, fee
///   payments, hifz records) by their dates; empty when there is no data.
/// - notices: passed through as-is (datasource fetches latest 3 titles).
DashboardStatsModel aggregateDashboardStats({
  required List<Map<String, dynamic>> students,
  required List<Map<String, dynamic>> teachers,
  required List<Map<String, dynamic>> attendanceToday,
  required List<Map<String, dynamic>> feeVouchers,
  required List<Map<String, dynamic>> hifzRecords,
  required List<String> noticeTitles,
  required DateTime now,
  int pendingLeaveCount = 0,
}) {
  final activeStudents =
      students.where((s) => s['is_active'] != false).toList();

  final totalStaff = teachers.where((t) {
    final status = _string(t['status']).trim().toLowerCase();
    return status.isEmpty || status == 'active';
  }).length;

  double attendancePercentage(bool staff) {
    var marked = 0;
    var present = 0;
    for (final row in attendanceToday) {
      final type = _string(row['type']).trim().toLowerCase();
      final isStaff = type == 'staff' || type == 'teacher';
      if (isStaff != staff) continue;
      final date = _date(row['date']);
      if (date != null && !_isSameDay(date, now)) continue;
      marked++;
      if (_string(row['status']).trim().toLowerCase() == 'present') {
        present++;
      }
    }
    if (marked == 0) return 0;
    return present / marked * 100;
  }

  var monthlyFeeCollected = 0.0;
  var outstandingFees = 0.0;
  for (final voucher in feeVouchers) {
    final total = _number(voucher['total_amount']);
    final paid = _number(voucher['paid_amount']);
    final due = total - paid;
    if (due > 0) outstandingFees += due;
    final paymentDate = _date(voucher['payment_date']);
    if (paymentDate != null && _isSameMonth(paymentDate, now)) {
      monthlyFeeCollected += paid;
    }
  }

  final hifzStudentsCount = activeStudents.where((s) {
    if (s['is_hifz_student'] == true) return true;
    final grade = _string(s['grade_or_department']).trim().toLowerCase();
    return grade.contains('hifz') || grade.contains('حفظ');
  }).length;

  final completedThisMonth = <String>{};
  for (final record in hifzRecords) {
    if (_number(record['current_para']) < 30) continue;
    final recordDate = _date(record['record_date']);
    if (recordDate == null || !_isSameMonth(recordDate, now)) continue;
    completedThisMonth.add(_studentKey(record));
  }

  return DashboardStatsModel(
    totalStudents: activeStudents.length,
    totalStaff: totalStaff,
    studentAttendancePercentage: attendancePercentage(false),
    staffAttendancePercentage: attendancePercentage(true),
    monthlyFeeCollected: monthlyFeeCollected,
    outstandingFees: outstandingFees,
    hifzStudentsCount: hifzStudentsCount,
    hifzCompletionsThisMonth: completedThisMonth.length,
    recentActivities: _recentActivities(
      students: students,
      feeVouchers: feeVouchers,
      hifzRecords: hifzRecords,
    ),
    notices: noticeTitles,
    pendingLeaveCount: pendingLeaveCount,
  );
}

List<String> _recentActivities({
  required List<Map<String, dynamic>> students,
  required List<Map<String, dynamic>> feeVouchers,
  required List<Map<String, dynamic>> hifzRecords,
}) {
  final events = <(DateTime, String)>[];

  for (final student in students) {
    final name = _string(student['full_name']).trim();
    final admissionDate = _date(student['admission_date']);
    if (name.isEmpty || admissionDate == null) continue;
    final grade = _string(student['grade_or_department']).trim();
    events.add((
      admissionDate,
      grade.isEmpty ? 'New admission: $name' : 'New admission: $name ($grade)',
    ));
  }

  for (final voucher in feeVouchers) {
    final paid = _number(voucher['paid_amount']);
    final paymentDate = _date(voucher['payment_date']);
    if (paid <= 0 || paymentDate == null) continue;
    final name = _string(voucher['student_name']).trim();
    final roll = _string(voucher['roll_number']).trim();
    final who = name.isEmpty
        ? (roll.isEmpty ? 'a student' : 'Roll #$roll')
        : (roll.isEmpty ? name : '$name (Roll #$roll)');
    events.add((
      paymentDate,
      'Fee payment received: $who — Rs. ${paid.toStringAsFixed(0)}',
    ));
  }

  for (final record in hifzRecords) {
    final name = _string(record['student_name']).trim();
    final recordDate = _date(record['record_date']);
    if (name.isEmpty || recordDate == null) continue;
    final para = _number(record['current_para']).toInt();
    events.add((
      recordDate,
      para >= 30
          ? 'Hifz completed: $name (Para $para)'
          : 'Hifz progress recorded: $name (Para $para)',
    ));
  }

  events.sort((a, b) => b.$1.compareTo(a.$1));
  return events.take(5).map((e) => e.$2).toList();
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
