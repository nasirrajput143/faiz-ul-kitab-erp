import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/leave_application_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/domain/calendar_leave_logic.dart';
import 'package:faiz_ul_kitab/features/exams/domain/exam.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';

/// Phase 8A: pure aggregation logic for the parent/student portal home
/// (child-switcher cards, diary, leave status, fee history, report
/// card). Everything here is a pure function of its inputs so it is
/// unit-testable with fakes (test/phase8_portal_reminders_test.dart);
/// the datasource only fetches rows RLS already fences to the linked
/// child / the signed-in student.
///
/// Also home of the shared Phase 8 setup detection: the Phase 8 tables
/// (notifications, library_issues, ...) only exist after
/// supabase/phase8_daily.sql has run, and every Phase 8 surface must
/// degrade to [phase8SetupUrdu] instead of crashing before that. The
/// Reminder Center (lib/features/reminders) reuses these helpers.

// ---------------------------------------------------------------------------
// Phase 8 setup detection (supabase/phase8_daily.sql)
// ---------------------------------------------------------------------------

/// Urdu-first message shown wherever a Phase 8 feature is needed but
/// the SQL has not run yet. Names the exact file, like Phase 6/7.
const String phase8SetupUrdu = 'یہ سہولت ابھی ڈیٹا بیس میں موجود نہیں ہے۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    'supabase/phase8_daily.sql فائل چلائیں، پھر دوبارہ کوشش کریں۔';

const String phase8SetupEnglish =
    'This feature is not set up in the database yet. '
    'Please ask the administrator to run '
    'supabase/phase8_daily.sql in the Supabase SQL Editor, '
    'then try again.';

/// Push-specific wording for the Reminder Center queue action: the
/// queued row can only be stored once the notifications table exists,
/// and actual delivery additionally needs the Firebase setup.
const String phase8PushSetupUrdu = 'پش نوٹیفکیشن ابھی ترتیب نہیں دی گئی۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    'supabase/phase8_daily.sql فائل چلائیں، پھر دوبارہ کوشش کریں۔ '
    'اس دوران واٹس ایپ یاددہانی استعمال کی جا سکتی ہے۔';

const String phase8PushSetupEnglish =
    'Push notifications are not configured yet. '
    'Please ask the administrator to run '
    'supabase/phase8_daily.sql in the Supabase SQL Editor, '
    'then try again. WhatsApp reminders work meanwhile.';

/// Thrown when a Phase 8 feature is used before the SQL has run.
/// [friendlyError] passes the Urdu/English wording through unchanged.
class Phase8SetupException extends UserFacingException {
  const Phase8SetupException({
    super.urduMessage = phase8SetupUrdu,
    super.englishMessage = phase8SetupEnglish,
  });

  const Phase8SetupException.push()
      : super(
          urduMessage: phase8PushSetupUrdu,
          englishMessage: phase8PushSetupEnglish,
        );
}

/// Table names created by phase8_daily.sql that this workstream reads.
const List<String> phase8ObjectNames = [
  'notifications',
  'library_issues',
  'library_books',
];

/// True when [error] means a Phase 8 table/column does not exist yet.
/// Strict like isPhase6bSetupMissing: the error must also mention a
/// Phase 8 object, so a missing Phase 6/7 table keeps naming its own
/// SQL file instead of phase8_daily.sql.
bool isPhase8SetupMissing(Object? error) {
  if (error == null) return false;
  if (error is Phase8SetupException) return true;
  String? code;
  final text = StringBuffer(error.toString());
  if (error is PostgrestException) {
    code = error.code;
    text
      ..write(' ${error.message}')
      ..write(' ${error.details ?? ''}')
      ..write(' ${error.hint ?? ''}');
  }
  final lower = text.toString().toLowerCase();
  if (!phase8ObjectNames.any(lower.contains)) return false;
  if (code == '42P01' ||
      code == '42703' ||
      code == 'PGRST205' ||
      code == 'PGRST204') {
    return true;
  }
  return lower.contains('42p01') ||
      lower.contains('42703') ||
      lower.contains('pgrst205') ||
      lower.contains('pgrst204') ||
      lower.contains('does not exist') ||
      lower.contains('schema cache') ||
      lower.contains('could not find') ||
      (lower.contains('column') && lower.contains('not found')) ||
      (lower.contains('relation') && lower.contains('not found'));
}

// ---------------------------------------------------------------------------
// Attendance card
// ---------------------------------------------------------------------------

/// Attendance tallies for one student over the fetched window.
///
/// Percentage rule (same one the report card uses): present + late
/// count as attended; approved leave days are excluded from the
/// denominator so a child on sanctioned leave is not punished.
/// [percentage] is null when there are no countable records yet.
class PortalAttendanceSummary {
  final int present;
  final int absent;
  final int late;
  final int leave;

  const PortalAttendanceSummary({
    this.present = 0,
    this.absent = 0,
    this.late = 0,
    this.leave = 0,
  });

  int get total => present + absent + late + leave;

  /// Days that count toward the percentage (leave excluded).
  int get countable => present + absent + late;

  double? get percentage =>
      countable == 0 ? null : ((present + late) / countable) * 100;

  /// e.g. "42 حاضر • 3 غیر حاضر • 1 رخصت" pieces are built in the UI;
  /// this is the plain counts label for tests/subtitles.
  String get countsLabel =>
      '$present present • $absent absent • $late late • $leave leave';
}

PortalAttendanceSummary summarizeAttendance(
  List<AttendanceRecord> records,
) {
  var present = 0, absent = 0, late = 0, leave = 0;
  for (final r in records) {
    switch (r.status) {
      case AttendanceStatus.present:
        present++;
      case AttendanceStatus.absent:
        absent++;
      case AttendanceStatus.late:
        late++;
      case AttendanceStatus.leave:
        leave++;
    }
  }
  return PortalAttendanceSummary(
    present: present,
    absent: absent,
    late: late,
    leave: leave,
  );
}

// ---------------------------------------------------------------------------
// Fee dues card + payment history
// ---------------------------------------------------------------------------

/// What a family still owes across all of one child's vouchers.
class PortalFeeDuesSummary {
  /// Sum of remainingAmount over every voucher with a balance.
  final double totalDue;

  /// Vouchers with a balance whose due date has passed.
  final int overdueCount;

  /// Vouchers with any balance still open.
  final int openCount;

  /// Earliest due date among open vouchers (null when nothing owed).
  final DateTime? nextDueDate;

  /// Months with an open balance, in voucher order, de-duplicated.
  final List<String> openMonths;

  const PortalFeeDuesSummary({
    this.totalDue = 0,
    this.overdueCount = 0,
    this.openCount = 0,
    this.nextDueDate,
    this.openMonths = const [],
  });

  bool get hasDues => totalDue > 0;
}

PortalFeeDuesSummary summarizeFeeDues(
  List<FeeVoucher> vouchers, {
  required DateTime today,
}) {
  final day = dateOnly(today);
  var totalDue = 0.0;
  var overdue = 0;
  var open = 0;
  DateTime? nextDue;
  final months = <String>[];
  for (final v in vouchers) {
    if (v.remainingAmount <= 0) continue;
    open++;
    totalDue += v.remainingAmount;
    if (dateOnly(v.dueDate).isBefore(day)) overdue++;
    if (nextDue == null || v.dueDate.isBefore(nextDue)) {
      nextDue = v.dueDate;
    }
    if (v.month.trim().isNotEmpty && !months.contains(v.month)) {
      months.add(v.month);
    }
  }
  return PortalFeeDuesSummary(
    totalDue: totalDue,
    overdueCount: overdue,
    openCount: open,
    nextDueDate: nextDue,
    openMonths: months,
  );
}

/// Vouchers newest-due first for the fee history list.
List<FeeVoucher> sortVouchersForHistory(List<FeeVoucher> vouchers) {
  final list = [...vouchers];
  list.sort((a, b) {
    final byDue = b.dueDate.compareTo(a.dueDate);
    return byDue != 0 ? byDue : b.month.compareTo(a.month);
  });
  return list;
}

// ---------------------------------------------------------------------------
// Latest published result card + report card rows
// ---------------------------------------------------------------------------

/// The most recent PUBLISHED exam result for one student.
class PortalLatestResult {
  final Exam exam;
  final double totalMarks;
  final double obtainedMarks;
  final int subjectCount;

  const PortalLatestResult({
    required this.exam,
    required this.totalMarks,
    required this.obtainedMarks,
    required this.subjectCount,
  });

  double get percentage =>
      totalMarks <= 0 ? 0 : (obtainedMarks / totalMarks) * 100;

  String grade([GradingScale? scale]) => gradeForPercentage(percentage, scale);
}

/// Picks the latest published exam that actually has marks for this
/// student. Unpublished exams are filtered out here as well as by RLS,
/// so a staff preview can never leak an unpublished result into the
/// portal card. "Latest" = greatest end/start date, then name.
PortalLatestResult? latestPublishedResult({
  required List<Exam> exams,
  required List<ExamSubject> subjects,
  required List<ExamMark> marks,
}) {
  final published = exams.where((e) => e.isPublished).toList();
  if (published.isEmpty || marks.isEmpty) return null;
  final publishedIds = published.map((e) => e.id).toSet();
  final ownMarks = marks.where((m) => publishedIds.contains(m.examId));
  if (ownMarks.isEmpty) return null;

  DateTime examDate(Exam e) =>
      e.endDate ?? e.startDate ?? DateTime.fromMillisecondsSinceEpoch(0);
  final withMarks =
      published.where((e) => ownMarks.any((m) => m.examId == e.id)).toList()
        ..sort((a, b) {
          final byDate = examDate(b).compareTo(examDate(a));
          return byDate != 0 ? byDate : b.name.compareTo(a.name);
        });
  if (withMarks.isEmpty) return null;
  final exam = withMarks.first;

  final examSubjects = subjects.where((s) => s.examId == exam.id).toList();
  final marksBySubject = {
    for (final m in ownMarks.where((m) => m.examId == exam.id))
      m.examSubjectId: m,
  };
  var total = 0.0;
  var obtained = 0.0;
  var counted = 0;
  for (final s in examSubjects) {
    final mark = marksBySubject[s.id];
    if (mark == null) continue;
    counted++;
    total += s.totalMarks;
    obtained += mark.countedMarks;
  }
  if (counted == 0) return null;
  return PortalLatestResult(
    exam: exam,
    totalMarks: total,
    obtainedMarks: obtained,
    subjectCount: counted,
  );
}

/// Converts one published exam's marks into the legacy
/// [ExamResultModel] rows the report-card PDF builder consumes, so a
/// parent/student can print a report card for a Phase 6c exam even
/// when no legacy exam_results rows exist. Only subjects with a mark
/// row for this student are included; absent subjects keep their flag.
List<ExamResultModel> reportCardRowsForPublishedExam({
  required Exam exam,
  required List<ExamSubject> subjects,
  required List<ExamMark> marks,
  required String studentId,
  required String studentName,
  required String rollNumber,
  required String department,
  GradingScale? scale,
}) {
  if (!exam.isPublished) return const [];
  final marksBySubject = {
    for (final m in marks.where((m) => m.examId == exam.id)) m.examSubjectId: m,
  };
  final rows = <ExamResultModel>[];
  for (final s in subjects.where((s) => s.examId == exam.id)) {
    final mark = marksBySubject[s.id];
    if (mark == null) continue;
    final pct =
        s.totalMarks <= 0 ? 0.0 : (mark.countedMarks / s.totalMarks) * 100;
    rows.add(ExamResultModel(
      id: mark.id.isNotEmpty ? mark.id : '${exam.id}-${s.id}',
      studentId: studentId,
      studentName: studentName,
      rollNumber: rollNumber,
      examTitle: exam.displayTitle,
      department: department,
      subject: s.subjectName,
      totalMarks: s.totalMarks,
      obtainedMarks: mark.countedMarks,
      percentage: pct,
      grade: gradeForPercentage(pct, scale),
      teacherRemarks: mark.remarks,
      examDate: exam.endDate ?? exam.startDate ?? DateTime.now(),
      isAbsent: mark.isAbsent,
    ));
  }
  rows.sort((a, b) => a.subject.compareTo(b.subject));
  return rows;
}

/// Legacy overall percentage (fallback card value before any Phase 6c
/// exam is published). Null when there are no legacy rows.
double? legacyOverallPercentage(List<ExamResultModel> results) {
  final total = results.fold<double>(0, (sum, r) => sum + r.totalMarks);
  if (total <= 0) return null;
  final obtained = results.fold<double>(0, (sum, r) => sum + r.obtainedMarks);
  return (obtained / total) * 100;
}

// ---------------------------------------------------------------------------
// Today's timetable + diary
// ---------------------------------------------------------------------------

const List<String> _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

String weekdayName(DateTime date) => _weekdayNames[date.weekday - 1];

/// Urdu weekday names for the timetable header.
String weekdayNameUrdu(DateTime date) => const [
      'پیر',
      'منگل',
      'بدھ',
      'جمعرات',
      'جمعہ',
      'ہفتہ',
      'اتوار',
    ][date.weekday - 1];

/// Entries scheduled for [date]'s weekday, ordered by start time.
/// day_of_week is free text in the timetable table, so matching is
/// case-insensitive and also accepts 3-letter abbreviations ("Mon").
List<TimetableModel> timetableForDate(
  List<TimetableModel> entries,
  DateTime date,
) {
  final full = weekdayName(date).toLowerCase();
  final short = full.substring(0, 3);
  final list = entries.where((e) {
    final day = e.dayOfWeek.trim().toLowerCase();
    return day == full || day == short;
  }).toList();
  list.sort((a, b) => a.startTime.compareTo(b.startTime));
  return list;
}

/// Diary entries newest first; today's homework floats to the top of
/// the portal preview while older entries stay visible below.
List<StudentDiaryModel> sortDiaryForPortal(List<StudentDiaryModel> entries) {
  final list = [...entries];
  list.sort((a, b) {
    final byDate = dateOnly(b.date).compareTo(dateOnly(a.date));
    return byDate != 0 ? byDate : a.subject.compareTo(b.subject);
  });
  return list;
}

bool isDiaryForDate(StudentDiaryModel entry, DateTime date) =>
    isSameDay(entry.date, date);

// ---------------------------------------------------------------------------
// Leave status + upcoming events (portal views of Phase 7 data)
// ---------------------------------------------------------------------------

/// Only the applications about [studentId], newest first. RLS already
/// fences the read to linked children / self; this filter keeps a
/// parent with several children from seeing one child's leave under
/// another child's name after switching.
List<LeaveApplicationModel> leaveForStudent(
  List<LeaveApplicationModel> applications,
  String studentId,
) {
  final list = applications
      .where((a) => a.personType == 'student' && a.studentId == studentId)
      .toList();
  list.sort((a, b) {
    final byCreated =
        (b.createdAt ?? b.startDate).compareTo(a.createdAt ?? a.startDate);
    return byCreated != 0 ? byCreated : b.startDate.compareTo(a.startDate);
  });
  return list;
}

/// Upcoming events/holidays visible to [role] ('parent' | 'student'),
/// soonest first, capped for the portal card.
List<CalendarEventModel> portalUpcomingEvents(
  List<CalendarEventModel> events, {
  required String role,
  required DateTime from,
  int limit = 5,
}) =>
    upcomingEvents(
      visibleEventsForRole(events, role),
      from: from,
      limit: limit,
    );

/// Bilingual leave-status label used by chips in both portals.
({String en, String ur}) leaveStatusLabel(String status) {
  switch (status.toLowerCase().trim()) {
    case 'approved':
      return (en: 'Approved', ur: 'منظور شدہ');
    case 'rejected':
      return (en: 'Rejected', ur: 'مسترد');
    default:
      return (en: 'Pending', ur: 'زیرِ غور');
  }
}
