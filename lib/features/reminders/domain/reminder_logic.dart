import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/leave_application_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/domain/calendar_leave_logic.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';

/// Phase 8E Reminder Center: pure aggregation logic.
///
/// The datasource fetches raw rows (today's attendance, fee vouchers,
/// leave applications, library_issues, calendar events, students);
/// everything that decides *who needs a reminder, what it says, and
/// where a queued push goes* lives here as pure functions so it is
/// unit-tested with fakes (test/phase8_portal_reminders_test.dart).
///
/// Delivery channels per item:
///  - WhatsApp click-to-chat to the guardian phone (existing wa.me
///    pattern via buildWhatsAppUri in core/utils/phone_utils.dart).
///  - "Queue push": one row in the Phase 8 `notifications` table
///    (see [notificationPayloadFor]); a future sender resolves the
///    audience/student to device tokens. Before phase8_daily.sql runs
///    the insert fails and the UI shows the Urdu setup message.

enum ReminderKind {
  absentee,
  feeDefaulter,
  pendingLeave,
  libraryOverdue,
  upcomingEvent,
}

/// One actionable reminder row in the center.
class ReminderItem {
  final ReminderKind kind;

  /// Stable id for UI state (queued/spinner), e.g. 'absent:<studentId>'.
  final String id;
  final String title;
  final String subtitle;

  /// Student the reminder is about, when applicable.
  final String? studentId;
  final String studentName;

  /// Guardian mobile for WhatsApp, when known/valid-looking. The UI
  /// still validates through normalizePakistaniPhone before launching.
  final String? guardianPhone;

  final double? amountDue;
  final DateTime? dueDate;

  /// Whole days past [dueDate] (0 when due today / not applicable).
  final int daysOverdue;

  /// notifications.audience value for a queued push:
  /// 'parents' | 'admin' | 'all' | 'students' | 'teachers'.
  final String audience;

  /// Extra notifications.data entries (ids for the future sender).
  final Map<String, dynamic> data;

  /// Pre-filled Urdu WhatsApp message.
  final String whatsappMessage;

  /// Push notification title/body (Urdu-first, like WhatsApp).
  final String pushTitle;
  final String pushBody;

  const ReminderItem({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    this.studentId,
    this.studentName = '',
    this.guardianPhone,
    this.amountDue,
    this.dueDate,
    this.daysOverdue = 0,
    required this.audience,
    this.data = const {},
    required this.whatsappMessage,
    required this.pushTitle,
    required this.pushBody,
  });

  bool get hasPhone => (guardianPhone ?? '').trim().isNotEmpty;
}

/// The aggregated center: one list per section plus section-level
/// setup/error notes (e.g. library before phase8_daily.sql).
class ReminderCenterData {
  final List<ReminderItem> absentees;
  final List<ReminderItem> feeDefaulters;
  final List<ReminderItem> pendingLeave;
  final List<ReminderItem> libraryOverdue;
  final List<ReminderItem> upcomingEvents;

  /// section key -> friendly message when that section could not load
  /// (setup pending / offline). Other sections still render.
  final Map<String, String> sectionErrors;

  const ReminderCenterData({
    this.absentees = const [],
    this.feeDefaulters = const [],
    this.pendingLeave = const [],
    this.libraryOverdue = const [],
    this.upcomingEvents = const [],
    this.sectionErrors = const {},
  });

  List<ReminderItem> get all => [
        ...absentees,
        ...feeDefaulters,
        ...pendingLeave,
        ...libraryOverdue,
        ...upcomingEvents,
      ];

  int get totalCount => all.length;

  double get totalFeeDue =>
      feeDefaulters.fold<double>(0, (sum, item) => sum + (item.amountDue ?? 0));
}

int _daysOverdue(DateTime due, DateTime today) {
  final days = dateOnly(today).difference(dateOnly(due)).inDays;
  return days > 0 ? days : 0;
}

// ---------------------------------------------------------------------------
// Today's absentees
// ---------------------------------------------------------------------------

/// Students marked absent on [today]. Students with approved leave
/// covering today are excluded (they are not unexplained absentees),
/// duplicates collapse to one row, staff records are ignored.
List<ReminderItem> absenteeReminders({
  required List<AttendanceRecord> records,
  required Map<String, Student> studentsById,
  required DateTime today,
  Set<String> approvedLeaveStudentIds = const {},
}) {
  final seen = <String>{};
  final items = <ReminderItem>[];
  for (final r in records) {
    if (r.type.toLowerCase() != 'student') continue;
    if (r.status != AttendanceStatus.absent) continue;
    if (!isSameDay(r.date, today)) continue;
    if (approvedLeaveStudentIds.contains(r.personId)) continue;
    if (!seen.add(r.personId)) continue;
    final student = studentsById[r.personId];
    final name = student?.fullName ?? r.name;
    final roll = student?.rollNumber ?? r.rollOrEmployeeNumber;
    final dept = student?.gradeOrDepartment ?? r.departmentOrGrade;
    items.add(ReminderItem(
      kind: ReminderKind.absentee,
      id: 'absent:${r.personId}',
      title: name,
      subtitle: [
        if (roll.trim().isNotEmpty) 'Roll $roll',
        if (dept.trim().isNotEmpty) dept,
        'Absent today / آج غیر حاضر',
      ].join(' • '),
      studentId: r.personId,
      studentName: name,
      guardianPhone: student?.guardianPhone,
      dueDate: dateOnly(today),
      audience: 'parents',
      data: {'kind': 'absentee', 'student_id': r.personId},
      whatsappMessage: 'السلام علیکم! محترم سرپرست، $name آج '
          '(${displayDate(today)}) مدرسے سے غیر حاضر ہیں۔ '
          'براہ کرم وجہ سے آگاہ فرمائیں۔ جزاک اللہ۔',
      pushTitle: 'غیر حاضری کی اطلاع',
      pushBody: '$name آج غیر حاضر ہیں۔ براہ کرم وجہ سے آگاہ فرمائیں۔',
    ));
  }
  items.sort((a, b) => a.title.compareTo(b.title));
  return items;
}

// ---------------------------------------------------------------------------
// Fee defaulters (due soon + overdue)
// ---------------------------------------------------------------------------

/// One reminder per student whose open balance is overdue or due
/// within [dueSoonDays]. Vouchers are grouped per student (months
/// listed together, earliest due date drives the overdue count),
/// sorted most-overdue first, then largest amount.
List<ReminderItem> feeDefaulterReminders({
  required List<FeeVoucher> vouchers,
  required Map<String, Student> studentsById,
  required DateTime today,
  int dueSoonDays = 3,
}) {
  final day = dateOnly(today);
  final horizon = day.add(Duration(days: dueSoonDays));
  final byStudent = <String, List<FeeVoucher>>{};
  for (final v in vouchers) {
    if (v.remainingAmount <= 0) continue;
    if (dateOnly(v.dueDate).isAfter(horizon)) continue;
    final key = v.studentId.trim().isNotEmpty
        ? v.studentId.trim()
        : 'roll:${v.rollNumber.trim().toLowerCase()}';
    byStudent.putIfAbsent(key, () => []).add(v);
  }

  final items = <ReminderItem>[];
  for (final entry in byStudent.entries) {
    final own = entry.value;
    final first = own.first;
    final student = studentsById[first.studentId];
    final name = student?.fullName ?? first.studentName;
    final totalDue = own.fold<double>(0, (sum, v) => sum + v.remainingAmount);
    final earliestDue =
        own.map((v) => v.dueDate).reduce((a, b) => a.isBefore(b) ? a : b);
    final overdue = _daysOverdue(earliestDue, day);
    final months = <String>[];
    for (final v in own) {
      if (v.month.trim().isNotEmpty && !months.contains(v.month)) {
        months.add(v.month);
      }
    }
    items.add(ReminderItem(
      kind: ReminderKind.feeDefaulter,
      id: 'fee:${entry.key}',
      title: name,
      subtitle: [
        formatPkr(totalDue),
        if (months.isNotEmpty) months.join(', '),
        overdue > 0
            ? '$overdue days overdue / $overdue دن تاخیر'
            : 'Due ${displayDate(earliestDue)} / واجب الادا',
      ].join(' • '),
      studentId: first.studentId.trim().isEmpty ? null : first.studentId,
      studentName: name,
      guardianPhone: student?.guardianPhone,
      amountDue: totalDue,
      dueDate: earliestDue,
      daysOverdue: overdue,
      audience: 'parents',
      data: {
        'kind': 'fee_defaulter',
        'student_id': first.studentId,
        'amount_due': totalDue,
        'months': months,
      },
      whatsappMessage: 'السلام علیکم! محترم سرپرست، $name کی '
          '${months.isEmpty ? 'فیس' : '${months.join('، ')} کی فیس'} میں سے '
          '${formatPkr(totalDue)} واجب الادا ہے۔ '
          'براہ کرم جلد از جلد ادائیگی کر دیں۔ جزاک اللہ۔',
      pushTitle: 'فیس کی یاددہانی',
      pushBody: '$name کی فیس میں سے ${formatPkr(totalDue)} واجب الادا ہے۔',
    ));
  }
  items.sort((a, b) {
    final byOverdue = b.daysOverdue.compareTo(a.daysOverdue);
    if (byOverdue != 0) return byOverdue;
    return (b.amountDue ?? 0).compareTo(a.amountDue ?? 0);
  });
  return items;
}

// ---------------------------------------------------------------------------
// Pending leave
// ---------------------------------------------------------------------------

/// Pending leave applications awaiting an admin/principal decision,
/// oldest first (they have waited longest). WhatsApp goes to the
/// guardian for student leave; teacher leave has no guardian phone
/// here, so only the push queue (audience 'admin') applies.
List<ReminderItem> pendingLeaveReminders({
  required List<LeaveApplicationModel> applications,
  required Map<String, Student> studentsById,
}) {
  final pending = applications.where((a) => a.isPending).toList()
    ..sort((a, b) =>
        (a.createdAt ?? a.startDate).compareTo(b.createdAt ?? b.startDate));
  return [
    for (final a in pending)
      () {
        final student = a.studentId == null ? null : studentsById[a.studentId];
        final name = a.personName?.trim().isNotEmpty == true
            ? a.personName!
            : student?.fullName ??
                (a.personType == 'teacher' ? 'Teacher' : 'Student');
        return ReminderItem(
          kind: ReminderKind.pendingLeave,
          id: 'leave:${a.id}',
          title: name,
          subtitle: [
            '${displayDate(a.startDate)} - ${displayDate(a.endDate)}',
            a.leaveType,
            if (a.reason.trim().isNotEmpty) a.reason.trim(),
          ].join(' • '),
          studentId: a.studentId,
          studentName: name,
          guardianPhone: student?.guardianPhone,
          dueDate: a.startDate,
          audience: 'admin',
          data: {'kind': 'pending_leave', 'leave_id': a.id},
          whatsappMessage: 'السلام علیکم! $name کی رخصت کی درخواست '
              '(${displayDate(a.startDate)} تا ${displayDate(a.endDate)}) '
              'زیرِ غور ہے۔ فیصلے سے آگاہ کر دیا جائے گا۔ جزاک اللہ۔',
          pushTitle: 'رخصت کی درخواست زیرِ غور',
          pushBody: '$name کی رخصت کی درخواست '
              '(${displayDate(a.startDate)} تا ${displayDate(a.endDate)}) '
              'فیصلے کی منتظر ہے۔',
        );
      }(),
  ];
}

// ---------------------------------------------------------------------------
// Library overdue (library_issues may not exist before phase8 SQL)
// ---------------------------------------------------------------------------

/// One parsed library_issues row. Parsed from raw maps in the
/// datasource so this workstream does not depend on the library
/// feature's model classes; column names follow phase8_daily.sql
/// (member_type/member_id/member_name, book_id, due_date,
/// returned_at) with tolerant fallbacks.
class LibraryOverdueRow {
  final String id;
  final String bookTitle;
  final String memberType; // 'student' | 'teacher'
  final String memberId;
  final String memberName;
  final DateTime dueDate;
  final DateTime? returnedAt;

  const LibraryOverdueRow({
    required this.id,
    required this.bookTitle,
    required this.memberType,
    required this.memberId,
    required this.memberName,
    required this.dueDate,
    this.returnedAt,
  });

  bool get isReturned => returnedAt != null;

  factory LibraryOverdueRow.fromJson(
    Map<String, dynamic> json, {
    Map<String, String> bookTitlesById = const {},
  }) {
    final bookId = json['book_id']?.toString() ?? '';
    final title = (json['book_title'] ??
            json['title'] ??
            json['book_name'] ??
            bookTitlesById[bookId] ??
            '')
        .toString()
        .trim();
    return LibraryOverdueRow(
      id: json['id']?.toString() ?? '',
      bookTitle: title,
      memberType:
          (json['member_type']?.toString() ?? 'student').toLowerCase().trim(),
      memberId: (json['member_id'] ?? json['student_id'] ?? '').toString(),
      memberName:
          (json['member_name'] ?? json['student_name'] ?? '').toString(),
      dueDate: DateTime.tryParse(json['due_date']?.toString() ?? '') ??
          DateTime.now(),
      returnedAt: DateTime.tryParse(
          (json['returned_at'] ?? json['return_date'])?.toString() ?? ''),
    );
  }
}

/// Books still out past their due date, most overdue first.
List<ReminderItem> libraryOverdueReminders({
  required List<LibraryOverdueRow> rows,
  required Map<String, Student> studentsById,
  required DateTime today,
}) {
  final day = dateOnly(today);
  final overdueRows = rows
      .where((r) => !r.isReturned && dateOnly(r.dueDate).isBefore(day))
      .toList()
    ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  return [
    for (final r in overdueRows)
      () {
        final student =
            r.memberType == 'student' ? studentsById[r.memberId] : null;
        final name = r.memberName.trim().isNotEmpty
            ? r.memberName.trim()
            : student?.fullName ?? 'Student';
        final book = r.bookTitle.trim().isEmpty ? 'کتاب' : r.bookTitle.trim();
        final days = _daysOverdue(r.dueDate, day);
        return ReminderItem(
          kind: ReminderKind.libraryOverdue,
          id: 'library:${r.id}',
          title: name,
          subtitle: '$book • $days days overdue / $days دن تاخیر • '
              'due ${displayDate(r.dueDate)}',
          studentId: r.memberType == 'student' ? r.memberId : null,
          studentName: name,
          guardianPhone: student?.guardianPhone,
          dueDate: r.dueDate,
          daysOverdue: days,
          audience: r.memberType == 'teacher' ? 'teachers' : 'parents',
          data: {
            'kind': 'library_overdue',
            'issue_id': r.id,
            'student_id': r.memberType == 'student' ? r.memberId : null,
            'member_id': r.memberId,
          },
          whatsappMessage: 'السلام علیکم! محترم سرپرست، $name کے پاس '
              'لائبریری کی کتاب "$book" واپسی کی تاریخ '
              '(${displayDate(r.dueDate)}) سے $days دن تاخیر شدہ ہے۔ '
              'براہ کرم جلد واپس کر دیں۔ جزاک اللہ۔',
          pushTitle: 'لائبریری کتاب کی واپسی',
          pushBody: '"$book" کی واپسی $days دن تاخیر شدہ ہے۔ '
              'براہ کرم جلد واپس کر دیں۔',
        );
      }(),
  ];
}

// ---------------------------------------------------------------------------
// Upcoming events
// ---------------------------------------------------------------------------

/// Events/holidays starting within [withinDays] (including ones
/// already running), soonest first. Audience maps from the calendar
/// convention ('All'/'Students'/'Teachers'/'Parents') to the
/// notifications audience values.
List<ReminderItem> upcomingEventReminders({
  required List<CalendarEventModel> events,
  required DateTime today,
  int withinDays = 7,
}) {
  final day = dateOnly(today);
  final horizon = day.add(Duration(days: withinDays));
  final upcoming = events
      .where((e) =>
          !dateOnly(e.endDate).isBefore(day) &&
          !dateOnly(e.startDate).isAfter(horizon))
      .toList()
    ..sort((a, b) {
      final byStart = a.startDate.compareTo(b.startDate);
      return byStart != 0 ? byStart : a.title.compareTo(b.title);
    });
  return [
    for (final e in upcoming)
      ReminderItem(
        kind: ReminderKind.upcomingEvent,
        id: 'event:${e.id}',
        title: e.title,
        subtitle: [
          e.isHoliday ? 'Holiday / چھٹی' : 'Event / تقریب',
          e.startDate == e.endDate
              ? displayDate(e.startDate)
              : '${displayDate(e.startDate)} - ${displayDate(e.endDate)}',
          if ((e.description ?? '').trim().isNotEmpty) e.description!.trim(),
        ].join(' • '),
        dueDate: e.startDate,
        audience: notificationAudienceForEvent(e.audience),
        data: {'kind': 'upcoming_event', 'event_id': e.id},
        whatsappMessage: 'السلام علیکم! اطلاع: ${e.title} '
            '(${displayDate(e.startDate)}'
            '${e.startDate == e.endDate ? '' : ' تا ${displayDate(e.endDate)}'})'
            '${e.isHoliday ? ' — اس دن چھٹی ہوگی۔' : '۔'} جزاک اللہ۔',
        pushTitle: e.isHoliday ? 'چھٹی کی اطلاع' : 'تقریب کی اطلاع',
        pushBody: '${e.title} (${displayDate(e.startDate)})',
      ),
  ];
}

/// Calendar audience ('All' | 'Students' | 'Teachers' | 'Parents') ->
/// notifications.audience ('all' | 'students' | 'teachers' |
/// 'parents'). Unknown values fall back to 'all'.
String notificationAudienceForEvent(String audience) {
  switch (audience.trim().toLowerCase()) {
    case 'students':
    case 'student':
      return 'students';
    case 'teachers':
    case 'teacher':
      return 'teachers';
    case 'parents':
    case 'parent':
      return 'parents';
    default:
      return 'all';
  }
}

// ---------------------------------------------------------------------------
// Queued push payload (notifications table, phase8_daily.sql)
// ---------------------------------------------------------------------------

/// The exact row inserted into `notifications` for "queue push":
/// id/created_at/sent_at are database-generated; user_id stays null
/// for audience sends (the sender resolves parents/admins from
/// audience + data.student_id), status starts 'queued'.
Map<String, dynamic> notificationPayloadFor(ReminderItem item) {
  return {
    'user_id': null,
    'audience': item.audience,
    'title': item.pushTitle,
    'body': item.pushBody,
    'data': {
      ...item.data,
      if (item.studentId != null) 'student_id': item.studentId,
      if (item.studentName.trim().isNotEmpty) 'student_name': item.studentName,
    },
    'status': 'queued',
  };
}

/// Aggregates every section from raw rows. Pure: the datasource (or a
/// test fake) supplies the rows, this decides the reminders.
ReminderCenterData buildReminderCenter({
  required List<AttendanceRecord> attendanceToday,
  required List<FeeVoucher> vouchers,
  required List<LeaveApplicationModel> leaveApplications,
  required List<LibraryOverdueRow> libraryRows,
  required List<CalendarEventModel> events,
  required List<Student> students,
  required DateTime today,
  Set<String> approvedLeaveStudentIds = const {},
  Map<String, String> sectionErrors = const {},
}) {
  final studentsById = {for (final s in students) s.id: s};
  return ReminderCenterData(
    absentees: absenteeReminders(
      records: attendanceToday,
      studentsById: studentsById,
      today: today,
      approvedLeaveStudentIds: approvedLeaveStudentIds,
    ),
    feeDefaulters: feeDefaulterReminders(
      vouchers: vouchers,
      studentsById: studentsById,
      today: today,
    ),
    pendingLeave: pendingLeaveReminders(
      applications: leaveApplications,
      studentsById: studentsById,
    ),
    libraryOverdue: libraryOverdueReminders(
      rows: libraryRows,
      studentsById: studentsById,
      today: today,
    ),
    upcomingEvents: upcomingEventReminders(events: events, today: today),
    sectionErrors: sectionErrors,
  );
}
