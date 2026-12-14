import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/leave_application_model.dart';

/// Phase 7 (Calendar & Leave) pure logic + setup detection.
///
/// Everything here is a pure function of its inputs so it is
/// unit-testable without a backend (test/phase7a_calendar_leave_test.dart).
/// The tables only exist after supabase/phase7_operations.sql has run;
/// until then the calendar/leave screens show [phase7SetupUrdu] /
/// [phase7SetupEnglish] and attendance keeps working without the
/// holiday banner / leave pre-select, exactly like the Phase 6
/// graceful-degradation pattern (lib/core/errors/setup_errors.dart).

/// Urdu-first message shown wherever Calendar & Leave is needed but
/// the Phase 7 SQL has not run yet.
const String phase7SetupUrdu =
    'تقویم اور رخصت کا نظام ابھی ڈیٹا بیس میں موجود نہیں ہے۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    'supabase/phase7_operations.sql فائل چلائیں، پھر دوبارہ کوشش کریں۔';

const String phase7SetupEnglish =
    'Calendar & Leave is not set up in the database yet. '
    'Please ask the administrator to run '
    'supabase/phase7_operations.sql in the Supabase SQL Editor, '
    'then try again.';

/// Thrown when a Phase 7 calendar/leave feature is used before the
/// SQL has run. [friendlyError] passes the wording through unchanged.
class Phase7SetupException extends UserFacingException {
  const Phase7SetupException({
    super.urduMessage = phase7SetupUrdu,
    super.englishMessage = phase7SetupEnglish,
  });
}

/// Table names created by the Phase 7 calendar/leave SQL fragment.
const List<String> phase7CalendarLeaveObjectNames = [
  'calendar_events',
  'leave_applications',
];

/// True when [error] means a Phase 7 calendar/leave table does not
/// exist yet (the SQL file has not run), as opposed to a real failure
/// such as an RLS denial (42501). Strict like isPhase6bSetupMissing:
/// the error must mention a Phase 7 object, so a missing Phase 6 table
/// keeps naming its own SQL file.
bool isPhase7CalendarLeaveSetupMissing(Object? error) {
  if (error == null) return false;
  if (error is Phase7SetupException) return true;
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
  final mentionsPhase7Object =
      phase7CalendarLeaveObjectNames.any((name) => lower.contains(name));
  if (!mentionsPhase7Object) return false;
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
// Dates
// ---------------------------------------------------------------------------

/// Strips the time part so date-range comparisons are day-exact.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Inclusive day-range overlap: [aStart, aEnd] vs [bStart, bEnd].
/// Adjacent ranges (one ends the day before the other starts) do NOT
/// overlap; sharing a single day DOES.
bool rangesOverlap(
  DateTime aStart,
  DateTime aEnd,
  DateTime bStart,
  DateTime bEnd,
) {
  final aS = dateOnly(aStart);
  final aE = dateOnly(aEnd);
  final bS = dateOnly(bStart);
  final bE = dateOnly(bEnd);
  return !aS.isAfter(bE) && !bS.isAfter(aE);
}

/// True when [date] falls inside the inclusive range [start, end].
bool dateInRange(DateTime date, DateTime start, DateTime end) {
  final d = dateOnly(date);
  return !d.isBefore(dateOnly(start)) && !d.isAfter(dateOnly(end));
}

// ---------------------------------------------------------------------------
// Leave overlap
// ---------------------------------------------------------------------------

/// True when a new leave for [start]..[end] would clash with any of
/// [existing] (the same person's applications). Rejected applications
/// never block; pending and approved ones do. [excludeId] skips one
/// application (e.g. the one being edited). A reversed range
/// (end before start) is treated as invalid and reported as
/// overlapping so the caller blocks it — callers should validate the
/// range first for a clearer message.
bool hasOverlap(
  Iterable<LeaveApplicationModel> existing,
  DateTime start,
  DateTime end, {
  String? excludeId,
}) {
  if (dateOnly(end).isBefore(dateOnly(start))) return true;
  for (final app in existing) {
    if (excludeId != null && app.id == excludeId) continue;
    if (app.isRejected) continue;
    if (rangesOverlap(start, end, app.startDate, app.endDate)) return true;
  }
  return false;
}

/// The first clashing application, for naming it in the error message,
/// or null when [hasOverlap] would be false for a valid range.
LeaveApplicationModel? firstOverlap(
  Iterable<LeaveApplicationModel> existing,
  DateTime start,
  DateTime end, {
  String? excludeId,
}) {
  for (final app in existing) {
    if (excludeId != null && app.id == excludeId) continue;
    if (app.isRejected) continue;
    if (rangesOverlap(start, end, app.startDate, app.endDate)) return app;
  }
  return null;
}

/// Filters applications by a status tab value:
/// 'all' | 'pending' | 'approved' | 'rejected' (case-insensitive).
List<LeaveApplicationModel> filterLeaveByStatus(
  List<LeaveApplicationModel> applications,
  String filter,
) {
  final f = filter.toLowerCase();
  if (f == 'all' || f.isEmpty) return List.of(applications);
  return applications.where((a) => a.status.toLowerCase() == f).toList();
}

// ---------------------------------------------------------------------------
// Calendar audience / visibility
// ---------------------------------------------------------------------------

/// Client-side audience check (RLS enforces the same rule in SQL).
/// admin/principal see everything; student/teacher/parent see 'All'
/// plus their own audience; accountant and unknown/empty roles see
/// 'All' only. Singular audience spellings ('Student') are tolerated,
/// like the notices filter.
bool isAudienceVisible(String audience, String role) {
  final r = role.toLowerCase().trim();
  if (r == 'admin' || r == 'principal') return true;
  final aud = audience.toLowerCase().trim();
  if (aud == 'all' || aud.isEmpty) return true;
  switch (r) {
    case 'student':
      return aud == 'students' || aud == 'student';
    case 'teacher':
      return aud == 'teachers' || aud == 'teacher';
    case 'parent':
      return aud == 'parents' || aud == 'parent';
    default:
      return false;
  }
}

List<CalendarEventModel> visibleEventsForRole(
  List<CalendarEventModel> events,
  String role,
) =>
    events.where((e) => isAudienceVisible(e.audience, role)).toList();

/// Events covering [date], sorted by start date then title.
List<CalendarEventModel> eventsOnDate(
  List<CalendarEventModel> events,
  DateTime date,
) {
  final list =
      events.where((e) => dateInRange(date, e.startDate, e.endDate)).toList();
  list.sort((a, b) {
    final byStart = a.startDate.compareTo(b.startDate);
    return byStart != 0 ? byStart : a.title.compareTo(b.title);
  });
  return list;
}

/// The holiday covering [date], or null. Used for the attendance
/// holiday banner.
CalendarEventModel? holidayOnDate(
  List<CalendarEventModel> events,
  DateTime date,
) {
  for (final e in eventsOnDate(events, date)) {
    if (e.isHoliday) return e;
  }
  return null;
}

bool isHolidayOnDate(List<CalendarEventModel> events, DateTime date) =>
    holidayOnDate(events, date) != null;

/// Next [limit] events that have not finished yet (end date today or
/// later), soonest first. Ongoing multi-day events are included.
List<CalendarEventModel> upcomingEvents(
  List<CalendarEventModel> events, {
  required DateTime from,
  int limit = 5,
}) {
  final today = dateOnly(from);
  final list =
      events.where((e) => !dateOnly(e.endDate).isBefore(today)).toList();
  list.sort((a, b) {
    final byStart = a.startDate.compareTo(b.startDate);
    return byStart != 0 ? byStart : a.title.compareTo(b.title);
  });
  return list.take(limit).toList();
}

// ---------------------------------------------------------------------------
// Month grid
// ---------------------------------------------------------------------------

/// One cell of a month grid. [inMonth] is false for the leading /
/// trailing days borrowed from the neighbouring months.
class MonthGridCell {
  final DateTime date;
  final bool inMonth;

  const MonthGridCell({required this.date, required this.inMonth});

  @override
  bool operator ==(Object other) =>
      other is MonthGridCell && other.date == date && other.inMonth == inMonth;

  @override
  int get hashCode => Object.hash(date, inMonth);

  @override
  String toString() => 'MonthGridCell($date, inMonth: $inMonth)';
}

/// Builds the weeks (rows of 7) covering [year]/[month], padded with
/// days from the previous/next month so every row is full.
/// [firstWeekday] uses DateTime.weekday numbering (Mon=1 .. Sun=7)
/// and defaults to Monday. Only the weeks the month actually spans
/// are returned (4–6 rows), never a fixed 6.
List<List<MonthGridCell>> monthGrid(
  int year,
  int month, {
  int firstWeekday = DateTime.monday,
}) {
  final first = DateTime(year, month, 1);
  // Days to step back from the 1st to reach the week's first weekday.
  final leading = (first.weekday - firstWeekday) % 7;
  final gridStart = first.subtract(Duration(days: leading));
  final daysInMonth = DateTime(year, month + 1, 0).day;
  final cellCount = ((leading + daysInMonth + 6) ~/ 7) * 7;

  final cells = List<MonthGridCell>.generate(cellCount, (i) {
    final date = gridStart.add(Duration(days: i));
    return MonthGridCell(
      date: date,
      inMonth: date.year == year && date.month == month,
    );
  });
  return [
    for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7),
  ];
}

/// Weekday header labels (EN short) in grid order for [firstWeekday].
List<String> weekdayLabels({int firstWeekday = DateTime.monday}) {
  const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return [
    for (var i = 0; i < 7; i++) labels[(firstWeekday - 1 + i) % 7],
  ];
}

const List<String> monthNamesEn = [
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

String monthTitle(int year, int month) => '${monthNamesEn[month - 1]} $year';

/// 'd/m/yyyy' display, matching the attendance page date chip.
String displayDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

// ---------------------------------------------------------------------------
// Attendance leave pre-select
// ---------------------------------------------------------------------------

/// The attendance status name to pre-select for a roster row, or null
/// to leave the row as-is.
///
/// Only an approved student leave covering the selected date
/// pre-selects 'leave' (AttendanceStatus.leave), and only when the
/// row is not already marked — an existing attendance record always
/// wins over the leave. Staff rows are not pre-selected (teacher
/// leave is decided/recorded separately; the roster type is 'staff').
///
/// [alreadyMarked] means a saved attendance_records row exists for
/// this person/date (in the roster that is `record.id.isNotEmpty`;
/// unmarked rows carry an empty id and default to present).
String? leavePreselectStatusName({
  required String personType,
  required bool alreadyMarked,
  required bool hasApprovedLeave,
}) {
  if (personType.toLowerCase() != 'student') return null;
  if (alreadyMarked) return null;
  if (!hasApprovedLeave) return null;
  return 'leave';
}

/// Student ids with an approved leave covering [date].
Set<String> approvedStudentLeaveIdsOnDate(
  Iterable<LeaveApplicationModel> applications,
  DateTime date,
) {
  return {
    for (final app in applications)
      if (app.personType.toLowerCase() == 'student' &&
          app.isApproved &&
          app.studentId != null &&
          dateInRange(date, app.startDate, app.endDate))
        app.studentId!,
  };
}
