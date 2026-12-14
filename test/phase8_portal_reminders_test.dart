import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/i18n/app_strings.dart';
import 'package:faiz_ul_kitab/core/utils/phone_utils.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'helpers/fake_auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/leave_application_model.dart';
import 'package:faiz_ul_kitab/features/exams/domain/exam.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/parent_portal/domain/portal_home_logic.dart';
import 'package:faiz_ul_kitab/features/reminders/data/reminders_datasource.dart';
import 'package:faiz_ul_kitab/features/reminders/domain/reminder_logic.dart';
import 'package:faiz_ul_kitab/features/reminders/presentation/pages/reminder_center_page.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';

// Phase 8 A+E: parent/student portal home logic + Reminder Center
// aggregation, all pure / faked — no backend involved.

final today = DateTime(2026, 12, 14); // Monday

Student student(String id, String name, {String phone = '0300-1234567'}) {
  return Student(
    id: id,
    rollNumber: 'R-$id',
    fullName: name,
    fatherName: 'Father $name',
    gradeOrDepartment: 'Class 5',
    isHifzStudent: false,
    guardianPhone: phone,
    admissionDate: DateTime(2026, 1, 1),
  );
}

AttendanceRecord attendance(
  String personId,
  AttendanceStatus status, {
  DateTime? date,
  String type = 'student',
  String name = 'Student',
}) {
  return AttendanceRecord(
    id: 'att-$personId-${status.name}',
    personId: personId,
    name: name,
    rollOrEmployeeNumber: 'R-$personId',
    type: type,
    date: date ?? today,
    status: status,
    departmentOrGrade: 'Class 5',
  );
}

FeeVoucher voucher({
  required String id,
  required String studentId,
  String studentName = 'Ali',
  String month = 'December 2026',
  double total = 5000,
  double paid = 0,
  required DateTime due,
}) {
  return FeeVoucher(
    id: id,
    studentId: studentId,
    studentName: studentName,
    rollNumber: 'R-$studentId',
    month: month,
    totalAmount: total,
    paidAmount: paid,
    status: paid >= total ? FeeStatus.paid : FeeStatus.pending,
    dueDate: due,
  );
}

LeaveApplicationModel leave({
  String id = 'l1',
  String status = 'pending',
  String? studentId = 's1',
  String personType = 'student',
  DateTime? created,
}) {
  return LeaveApplicationModel(
    id: id,
    personType: personType,
    studentId: personType == 'student' ? studentId : null,
    teacherId: personType == 'teacher' ? 't1' : null,
    leaveType: 'sick',
    startDate: DateTime(2026, 12, 15),
    endDate: DateTime(2026, 12, 16),
    reason: 'Fever',
    status: status,
    createdAt: created,
    personName: 'Ali',
  );
}

CalendarEventModel event({
  String id = 'e1',
  String title = 'Sports Day',
  String type = 'event',
  String audience = 'All',
  required DateTime start,
  DateTime? end,
}) {
  return CalendarEventModel(
    id: id,
    title: title,
    eventType: type,
    startDate: start,
    endDate: end ?? start,
    audience: audience,
  );
}

void main() {
  group('Phase 8 setup detection', () {
    test('missing notifications/library tables name phase8_daily.sql', () {
      expect(phase8SetupUrdu, contains('phase8_daily.sql'));
      expect(phase8PushSetupUrdu, contains('phase8_daily.sql'));
      expect(
        isPhase8SetupMissing(const PostgrestException(
          message: "Could not find the table 'public.notifications' "
              'in the schema cache',
          code: 'PGRST205',
        )),
        isTrue,
      );
      expect(
        isPhase8SetupMissing(const PostgrestException(
          message: 'relation "public.library_issues" does not exist',
          code: '42P01',
        )),
        isTrue,
      );
      expect(isPhase8SetupMissing(const Phase8SetupException.push()), isTrue);
    });

    test('other phases / real errors are not misclassified', () {
      expect(
        isPhase8SetupMissing(const PostgrestException(
          message: "Could not find the table 'public.calendar_events' "
              'in the schema cache',
          code: 'PGRST205',
        )),
        isFalse,
      );
      expect(
        isPhase8SetupMissing(const PostgrestException(
          message: 'permission denied for table notifications',
          code: '42501',
        )),
        isFalse,
      );
      expect(isPhase8SetupMissing(null), isFalse);
    });
  });

  group('portal attendance %', () {
    test('present+late count, leave excluded from denominator', () {
      final summary = summarizeAttendance([
        attendance('s1', AttendanceStatus.present),
        attendance('s1', AttendanceStatus.present),
        attendance('s1', AttendanceStatus.late),
        attendance('s1', AttendanceStatus.absent),
        attendance('s1', AttendanceStatus.leave),
        attendance('s1', AttendanceStatus.leave),
      ]);
      expect(summary.total, 6);
      expect(summary.countable, 4);
      expect(summary.percentage, 75.0);
    });

    test('no countable records -> null percentage (card shows —)', () {
      expect(summarizeAttendance(const []).percentage, isNull);
      expect(
        summarizeAttendance([attendance('s1', AttendanceStatus.leave)])
            .percentage,
        isNull,
      );
    });
  });

  group('portal fee dues', () {
    test('sums open balances, counts overdue, lists months', () {
      final summary = summarizeFeeDues(
        [
          voucher(
              id: 'v1',
              studentId: 's1',
              month: 'November 2026',
              total: 5000,
              paid: 2000,
              due: DateTime(2026, 11, 10)),
          voucher(
              id: 'v2',
              studentId: 's1',
              month: 'December 2026',
              total: 5000,
              due: DateTime(2026, 12, 20)),
          voucher(
              id: 'v3',
              studentId: 's1',
              month: 'October 2026',
              total: 5000,
              paid: 5000,
              due: DateTime(2026, 10, 10)),
        ],
        today: today,
      );
      expect(summary.totalDue, 8000);
      expect(summary.openCount, 2);
      expect(summary.overdueCount, 1);
      expect(summary.nextDueDate, DateTime(2026, 11, 10));
      expect(summary.openMonths, ['November 2026', 'December 2026']);
      expect(summary.hasDues, isTrue);
    });

    test('fully paid -> no dues', () {
      final summary = summarizeFeeDues(
        [
          voucher(
              id: 'v1',
              studentId: 's1',
              total: 5000,
              paid: 5000,
              due: DateTime(2026, 11, 10)),
        ],
        today: today,
      );
      expect(summary.hasDues, isFalse);
      expect(summary.nextDueDate, isNull);
    });
  });

  group('latest published result (published only)', () {
    final publishedOld = Exam(
      id: 'ex1',
      name: 'Mid-Term',
      isPublished: true,
      endDate: DateTime(2026, 10, 1),
    );
    final publishedNew = Exam(
      id: 'ex2',
      name: 'Final',
      term: 'Term 2',
      isPublished: true,
      endDate: DateTime(2026, 12, 1),
    );
    final unpublished = Exam(
      id: 'ex3',
      name: 'Secret Draft',
      isPublished: false,
      endDate: DateTime(2026, 12, 10),
    );
    final subjects = [
      const ExamSubject(
          id: 'sub1', examId: 'ex2', subjectName: 'Quran', totalMarks: 100),
      const ExamSubject(
          id: 'sub2', examId: 'ex2', subjectName: 'Math', totalMarks: 50),
      const ExamSubject(
          id: 'sub3', examId: 'ex3', subjectName: 'Quran', totalMarks: 100),
      const ExamSubject(
          id: 'sub4', examId: 'ex1', subjectName: 'Quran', totalMarks: 100),
    ];
    final marks = [
      const ExamMark(
          id: 'm1',
          examId: 'ex2',
          examSubjectId: 'sub1',
          rollNumber: 'R-s1',
          obtainedMarks: 90),
      const ExamMark(
          id: 'm2',
          examId: 'ex2',
          examSubjectId: 'sub2',
          rollNumber: 'R-s1',
          obtainedMarks: 30),
      const ExamMark(
          id: 'm3',
          examId: 'ex3',
          examSubjectId: 'sub3',
          rollNumber: 'R-s1',
          obtainedMarks: 100),
      const ExamMark(
          id: 'm4',
          examId: 'ex1',
          examSubjectId: 'sub4',
          rollNumber: 'R-s1',
          obtainedMarks: 50),
    ];

    test('picks newest published, ignores unpublished draft', () {
      final latest = latestPublishedResult(
        exams: [publishedOld, publishedNew, unpublished],
        subjects: subjects,
        marks: marks,
      );
      expect(latest, isNotNull);
      expect(latest!.exam.id, 'ex2');
      expect(latest.totalMarks, 150);
      expect(latest.obtainedMarks, 120);
      expect(latest.percentage, 80.0);
      expect(latest.subjectCount, 2);
    });

    test('nothing published -> null', () {
      expect(
        latestPublishedResult(
          exams: [unpublished],
          subjects: subjects,
          marks: marks,
        ),
        isNull,
      );
    });

    test('report card rows only for published exam subjects', () {
      final rows = reportCardRowsForPublishedExam(
        exam: publishedNew,
        subjects: subjects,
        marks: marks,
        studentId: 's1',
        studentName: 'Ali',
        rollNumber: 'R-s1',
        department: 'Class 5',
      );
      expect(rows.map((r) => r.subject), ['Math', 'Quran']);
      expect(rows.first.percentage, 60.0);
      expect(
        reportCardRowsForPublishedExam(
          exam: unpublished,
          subjects: subjects,
          marks: marks,
          studentId: 's1',
          studentName: 'Ali',
          rollNumber: 'R-s1',
          department: 'Class 5',
        ),
        isEmpty,
      );
    });

    test('legacy overall percentage fallback', () {
      ExamResultModel row(double total, double obtained) => ExamResultModel(
            id: 'r$total',
            studentId: 's1',
            studentName: 'Ali',
            rollNumber: 'R-s1',
            examTitle: 'Term 1',
            department: 'Class 5',
            subject: 'Quran',
            totalMarks: total,
            obtainedMarks: obtained,
            percentage: total == 0 ? 0 : obtained / total * 100,
            grade: 'A',
            teacherRemarks: '',
            examDate: today,
          );
      expect(legacyOverallPercentage([row(100, 80), row(50, 30)]),
          closeTo(73.33, 0.01));
      expect(legacyOverallPercentage(const []), isNull);
    });
  });

  group('portal timetable / diary / leave / events', () {
    test("today's timetable filters weekday (full + abbreviated)", () {
      TimetableModel entry(String day, String subject, String start) {
        return TimetableModel(
          id: '$day-$subject',
          department: 'Class 5',
          dayOfWeek: day,
          periodName: 'P1',
          startTime: start,
          endTime: '09:00',
          subject: subject,
          teacherName: 'Ustad',
          roomNumber: 'R1',
        );
      }

      final entries = [
        entry('Tuesday', 'Math', '08:00'),
        entry('Monday', 'Quran', '09:00'),
        entry('mon', 'Urdu', '08:00'),
      ];
      final monday = timetableForDate(entries, today);
      expect(monday.map((e) => e.subject), ['Urdu', 'Quran']);
      expect(weekdayName(today), 'Monday');
      expect(weekdayNameUrdu(today), 'پیر');
    });

    test('diary sorts newest first', () {
      StudentDiaryModel diary(String subject, DateTime date) {
        return StudentDiaryModel(
          id: subject,
          studentId: 's1',
          studentName: 'Ali',
          rollNumber: 'R-s1',
          department: 'Class 5',
          subject: subject,
          teacherName: 'Ustad',
          date: date,
          classwork: '',
          homework: 'Read page 5',
        );
      }

      final sorted = sortDiaryForPortal([
        diary('Math', DateTime(2026, 12, 12)),
        diary('Quran', today),
      ]);
      expect(sorted.first.subject, 'Quran');
      expect(isDiaryForDate(sorted.first, today), isTrue);
    });

    test('leave is fenced to the selected child only', () {
      final mine = leaveForStudent(
        [
          leave(id: 'l1', studentId: 's1'),
          leave(id: 'l2', studentId: 's2'),
          leave(id: 'l3', personType: 'teacher'),
        ],
        's1',
      );
      expect(mine.map((a) => a.id), ['l1']);
      expect(leaveStatusLabel('pending').ur, 'زیرِ غور');
      expect(leaveStatusLabel('approved').en, 'Approved');
    });

    test('upcoming events respect audience + date', () {
      final visible = portalUpcomingEvents(
        [
          event(
              id: 'e1',
              title: 'Parents Meeting',
              audience: 'Parents',
              start: DateTime(2026, 12, 20)),
          event(
              id: 'e2',
              title: 'Teachers Only',
              audience: 'Teachers',
              start: DateTime(2026, 12, 18)),
          event(id: 'e3', title: 'Old', start: DateTime(2026, 12, 1)),
          event(
              id: 'e4',
              title: 'Winter Break',
              type: 'holiday',
              start: DateTime(2026, 12, 25)),
        ],
        role: 'parent',
        from: today,
      );
      expect(visible.map((e) => e.id), ['e1', 'e4']);
      expect(visible.last.isHoliday, isTrue);
    });
  });

  group('reminder aggregation', () {
    final students = [
      student('s1', 'Ali'),
      student('s2', 'Bilal', phone: '0321-7654321'),
      student('s3', 'Usman', phone: ''),
    ];
    final byId = {for (final s in students) s.id: s};

    test('absentees: today only, no staff, no approved leave, deduped', () {
      final items = absenteeReminders(
        records: [
          attendance('s1', AttendanceStatus.absent, name: 'Ali'),
          attendance('s1', AttendanceStatus.absent, name: 'Ali'),
          attendance('s2', AttendanceStatus.absent, name: 'Bilal'),
          attendance('s3', AttendanceStatus.present, name: 'Usman'),
          attendance('t1', AttendanceStatus.absent, type: 'staff'),
          attendance('s3', AttendanceStatus.absent,
              date: DateTime(2026, 12, 13), name: 'Usman'),
        ],
        studentsById: byId,
        today: today,
        approvedLeaveStudentIds: {'s2'},
      );
      expect(items.map((i) => i.studentId), ['s1']);
      expect(items.single.guardianPhone, '0300-1234567');
      expect(items.single.audience, 'parents');
      expect(items.single.whatsappMessage, contains('Ali'));
      final uri = buildWhatsAppUri(
          phone: items.single.guardianPhone,
          message: items.single.whatsappMessage);
      expect(uri.toString(), startsWith('https://wa.me/923001234567'));
    });

    test('fee defaulters: grouped, due-soon included, future excluded', () {
      final items = feeDefaulterReminders(
        vouchers: [
          voucher(
              id: 'v1',
              studentId: 's1',
              studentName: 'Ali',
              month: 'November 2026',
              total: 5000,
              paid: 1000,
              due: DateTime(2026, 11, 10)),
          voucher(
              id: 'v2',
              studentId: 's1',
              studentName: 'Ali',
              month: 'December 2026',
              total: 5000,
              due: DateTime(2026, 12, 16)),
          voucher(
              id: 'v3',
              studentId: 's2',
              studentName: 'Bilal',
              total: 5000,
              due: DateTime(2026, 12, 13)),
          voucher(
              id: 'v4',
              studentId: 's3',
              studentName: 'Usman',
              total: 5000,
              due: DateTime(2027, 1, 10)),
          voucher(
              id: 'v5',
              studentId: 's2',
              studentName: 'Bilal',
              month: 'October 2026',
              total: 5000,
              paid: 5000,
              due: DateTime(2026, 10, 10)),
        ],
        studentsById: byId,
        today: today,
      );
      expect(items.map((i) => i.studentId), ['s1', 's2']);
      expect(items.first.amountDue, 9000);
      expect(items.first.daysOverdue, 34);
      expect(items.first.subtitle, contains('November 2026'));
      expect(items.last.daysOverdue, 1);
    });

    test('pending leave: pending only, oldest first, admin audience', () {
      final items = pendingLeaveReminders(
        applications: [
          leave(id: 'l2', created: DateTime(2026, 12, 13)),
          leave(id: 'l1', created: DateTime(2026, 12, 12)),
          leave(id: 'l3', status: 'approved'),
        ],
        studentsById: byId,
      );
      expect(items.map((i) => i.id), ['leave:l1', 'leave:l2']);
      expect(items.first.audience, 'admin');
      expect(items.first.guardianPhone, '0300-1234567');
    });

    test('library overdue: returned/future excluded, titles resolved', () {
      final rows = [
        LibraryOverdueRow.fromJson(
          {
            'id': 'i1',
            'book_id': 'b1',
            'member_type': 'student',
            'member_id': 's1',
            'member_name': 'Ali',
            'due_date': '2026-12-10',
            'returned_at': null,
          },
          bookTitlesById: const {'b1': 'Seerat-un-Nabi'},
        ),
        LibraryOverdueRow.fromJson({
          'id': 'i2',
          'book_id': 'b2',
          'member_type': 'student',
          'member_id': 's2',
          'member_name': 'Bilal',
          'due_date': '2026-12-01',
          'returned_at': '2026-12-05T10:00:00Z',
        }),
        LibraryOverdueRow.fromJson({
          'id': 'i3',
          'book_id': 'b3',
          'member_type': 'student',
          'member_id': 's3',
          'member_name': 'Usman',
          'due_date': '2026-12-20',
          'returned_at': null,
        }),
      ];
      final items = libraryOverdueReminders(
        rows: rows,
        studentsById: byId,
        today: today,
      );
      expect(items.map((i) => i.id), ['library:i1']);
      expect(items.single.daysOverdue, 4);
      expect(items.single.subtitle, contains('Seerat-un-Nabi'));
      expect(items.single.guardianPhone, '0300-1234567');
    });

    test('upcoming events: 7-day window, audience mapping', () {
      final items = upcomingEventReminders(
        events: [
          event(
              id: 'e1',
              title: 'Soon',
              audience: 'Parents',
              start: DateTime(2026, 12, 18)),
          event(id: 'e2', title: 'Far', start: DateTime(2027, 1, 5)),
          event(
              id: 'e3',
              title: 'Holiday',
              type: 'holiday',
              audience: 'Students',
              start: DateTime(2026, 12, 15)),
        ],
        today: today,
      );
      expect(items.map((i) => i.id), ['event:e3', 'event:e1']);
      expect(items.first.audience, 'students');
      expect(items.last.audience, 'parents');
      expect(notificationAudienceForEvent('All'), 'all');
      expect(notificationAudienceForEvent('Teachers'), 'teachers');
      expect(notificationAudienceForEvent('???'), 'all');
    });

    test('notification payload matches notifications table contract', () {
      final item = feeDefaulterReminders(
        vouchers: [
          voucher(
              id: 'v1',
              studentId: 's1',
              total: 5000,
              due: DateTime(2026, 12, 10)),
        ],
        studentsById: byId,
        today: today,
      ).single;
      final payload = notificationPayloadFor(item);
      expect(payload['user_id'], isNull);
      expect(payload['audience'], 'parents');
      expect(payload['status'], 'queued');
      expect(payload['title'], isNotEmpty);
      expect(payload['body'], contains('Ali'));
      final data = payload['data'] as Map<String, dynamic>;
      expect(data['kind'], 'fee_defaulter');
      expect(data['student_id'], 's1');
      expect(data['amount_due'], 5000);
      // No server-generated columns are sent by the client.
      expect(payload.containsKey('id'), isFalse);
      expect(payload.containsKey('created_at'), isFalse);
      expect(payload.containsKey('sent_at'), isFalse);
    });

    test('buildReminderCenter aggregates every section', () {
      final center = buildReminderCenter(
        attendanceToday: [attendance('s1', AttendanceStatus.absent)],
        vouchers: [
          voucher(
              id: 'v1',
              studentId: 's2',
              studentName: 'Bilal',
              total: 4000,
              due: DateTime(2026, 12, 10)),
        ],
        leaveApplications: [leave()],
        libraryRows: [
          LibraryOverdueRow(
            id: 'i1',
            bookTitle: 'Book',
            memberType: 'student',
            memberId: 's3',
            memberName: 'Usman',
            dueDate: DateTime(2026, 12, 1),
          ),
        ],
        events: [event(start: DateTime(2026, 12, 16))],
        students: students,
        today: today,
        sectionErrors: const {'library': 'setup pending'},
      );
      expect(center.absentees.length, 1);
      expect(center.feeDefaulters.length, 1);
      expect(center.pendingLeave.length, 1);
      expect(center.libraryOverdue.length, 1);
      expect(center.upcomingEvents.length, 1);
      expect(center.totalCount, 5);
      expect(center.totalFeeDue, 4000);
      expect(center.sectionErrors['library'], 'setup pending');
    });
  });

  group('i18n keys', () {
    test('Phase 8 portal/reminder keys exist in both languages', () {
      for (final key in [
        'select_child',
        'fee_dues',
        'latest_result',
        'todays_timetable',
        'upcoming_events',
        'leave_status',
        'fee_payment_history',
        'reminder_center',
        'todays_absentees',
        'fee_defaulters',
        'pending_leave',
        'library_overdue_books',
        'queue_push',
        'push_queued',
        'whatsapp_reminder',
      ]) {
        final entry = AppStrings.table[key];
        expect(entry, isNotNull, reason: key);
        expect(entry!.en.trim(), isNotEmpty, reason: key);
        expect(entry.ur.trim(), isNotEmpty, reason: key);
      }
    });
  });

  group('Reminder Center widget (fake datasource)', () {
    testWidgets('admin sees sections; queue push uses fake', (tester) async {
      final fake = _FakeRemindersDataSource();
      final bloc = _FakeAuthBloc(UserRole.admin);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AuthBloc>.value(
            value: bloc,
            child: ReminderCenterPage(dataSource: fake),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('Ali'), findsWidgets);
      expect(find.textContaining('Library'), findsWidgets);
      // Library setup error is shown, other sections still render.
      expect(find.textContaining('phase8_daily.sql'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.notifications_rounded).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(fake.queued.length, 1);
      expect(find.byIcon(Icons.check_circle_rounded), findsWidgets);
      // Let the SnackBar timer finish so no timer is left pending.
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('parent role is denied in-page', (tester) async {
      final bloc = _FakeAuthBloc(UserRole.parent);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AuthBloc>.value(
            value: bloc,
            child: ReminderCenterPage(dataSource: _FakeRemindersDataSource()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Admin / Principal Only'), findsOneWidget);
    });
  });
}

class _FakeRemindersDataSource implements RemindersDataSource {
  final List<ReminderItem> queued = [];

  @override
  Future<ReminderCenterData> loadReminderCenter({DateTime? today}) async {
    return buildReminderCenter(
      attendanceToday: [
        AttendanceRecord(
          id: 'a1',
          personId: 's1',
          name: 'Ali',
          rollOrEmployeeNumber: 'R-s1',
          type: 'student',
          date: today ?? DateTime.now(),
          status: AttendanceStatus.absent,
          departmentOrGrade: 'Class 5',
        ),
      ],
      vouchers: const [],
      leaveApplications: const [],
      libraryRows: const [],
      events: const [],
      students: [student('s1', 'Ali')],
      today: today ?? DateTime.now(),
      sectionErrors: const {
        'library': '$phase8SetupUrdu\n$phase8SetupEnglish',
      },
    );
  }

  @override
  Future<void> queuePush(ReminderItem item) async {
    queued.add(item);
  }
}

class _FakeAuthBloc extends AuthBloc {
  _FakeAuthBloc(UserRole role)
      : super(
          repository: AuthRepositoryImpl(
            remoteDataSource: FakeAuthRemoteDataSource(roleOnSignIn: role),
          ),
        ) {
    emit(
      AuthenticatedState(
        UserProfile(
          id: 'user-1',
          fullName: 'Test User',
          email: 'user@example.com',
          role: role,
        ),
      ),
    );
  }
}
