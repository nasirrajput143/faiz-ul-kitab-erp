import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/leave_application_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/domain/calendar_leave_logic.dart';

LeaveApplicationModel leave({
  String id = 'l1',
  String status = 'approved',
  required DateTime start,
  required DateTime end,
  String personType = 'student',
  String? studentId = 'student-1',
  String? teacherId,
}) {
  return LeaveApplicationModel(
    id: id,
    personType: personType,
    studentId: personType == 'student' ? studentId : null,
    teacherId: personType == 'teacher' ? (teacherId ?? 'teacher-1') : null,
    leaveType: 'sick',
    startDate: start,
    endDate: end,
    status: status,
  );
}

CalendarEventModel event({
  String id = 'e1',
  String title = 'Event',
  String eventType = 'event',
  String audience = 'All',
  required DateTime start,
  DateTime? end,
}) {
  return CalendarEventModel(
    id: id,
    title: title,
    eventType: eventType,
    startDate: start,
    endDate: end ?? start,
    audience: audience,
  );
}

void main() {
  group('leave overlap (hasOverlap)', () {
    final existing = [
      leave(start: DateTime(2026, 12, 10), end: DateTime(2026, 12, 12)),
    ];

    test('adjacent ranges do not overlap (day after / day before)', () {
      expect(
        hasOverlap(existing, DateTime(2026, 12, 13), DateTime(2026, 12, 14)),
        isFalse,
      );
      expect(
        hasOverlap(existing, DateTime(2026, 12, 8), DateTime(2026, 12, 9)),
        isFalse,
      );
    });

    test('sharing a single boundary day overlaps', () {
      expect(
        hasOverlap(existing, DateTime(2026, 12, 12), DateTime(2026, 12, 15)),
        isTrue,
      );
      expect(
        hasOverlap(existing, DateTime(2026, 12, 5), DateTime(2026, 12, 10)),
        isTrue,
      );
    });

    test('contained and containing ranges overlap', () {
      expect(
        hasOverlap(existing, DateTime(2026, 12, 11), DateTime(2026, 12, 11)),
        isTrue,
      );
      expect(
        hasOverlap(existing, DateTime(2026, 12, 1), DateTime(2026, 12, 31)),
        isTrue,
      );
    });

    test('same-day leave overlaps itself', () {
      final sameDay = [
        leave(start: DateTime(2026, 12, 10), end: DateTime(2026, 12, 10)),
      ];
      expect(
        hasOverlap(sameDay, DateTime(2026, 12, 10), DateTime(2026, 12, 10)),
        isTrue,
      );
      expect(
        hasOverlap(sameDay, DateTime(2026, 12, 11), DateTime(2026, 12, 11)),
        isFalse,
      );
    });

    test('rejected applications never block; pending does', () {
      final rejected = [
        leave(
          status: 'rejected',
          start: DateTime(2026, 12, 10),
          end: DateTime(2026, 12, 12),
        ),
      ];
      expect(
        hasOverlap(rejected, DateTime(2026, 12, 10), DateTime(2026, 12, 12)),
        isFalse,
      );
      final pending = [
        leave(
          status: 'pending',
          start: DateTime(2026, 12, 10),
          end: DateTime(2026, 12, 12),
        ),
      ];
      expect(
        hasOverlap(pending, DateTime(2026, 12, 11), DateTime(2026, 12, 11)),
        isTrue,
      );
    });

    test('excludeId skips the application being edited', () {
      expect(
        hasOverlap(
          existing,
          DateTime(2026, 12, 10),
          DateTime(2026, 12, 12),
          excludeId: 'l1',
        ),
        isFalse,
      );
    });

    test('time-of-day is ignored; reversed range is blocked', () {
      expect(
        hasOverlap(
          existing,
          DateTime(2026, 12, 12, 23, 59),
          DateTime(2026, 12, 13, 1),
        ),
        isTrue,
      );
      expect(
        hasOverlap(existing, DateTime(2026, 12, 15), DateTime(2026, 12, 14)),
        isTrue,
      );
      expect(
          hasOverlap(const [], DateTime(2026, 12, 10), DateTime(2026, 12, 10)),
          isFalse);
    });
  });

  group('month grid generation', () {
    test('Feb 2026 (starts Sunday): Monday-first, spills both sides', () {
      final weeks = monthGrid(2026, 2);
      expect(weeks.length, 5);
      for (final week in weeks) {
        expect(week.length, 7);
      }
      // First cell Mon 26 Jan 2026 (previous month), last Sun 1 Mar.
      expect(weeks.first.first.date, DateTime(2026, 1, 26));
      expect(weeks.first.first.inMonth, isFalse);
      expect(weeks.last.last.date, DateTime(2026, 3, 1));
      expect(weeks.last.last.inMonth, isFalse);
      final inMonth = weeks.expand((w) => w).where((c) => c.inMonth).toList();
      expect(inMonth.length, 28);
      expect(inMonth.first.date, DateTime(2026, 2, 1));
      expect(inMonth.last.date, DateTime(2026, 2, 28));
      // Every column keeps its weekday (Mon..Sun).
      for (final week in weeks) {
        for (var i = 0; i < 7; i++) {
          expect(week[i].date.weekday, i + 1);
        }
      }
    });

    test('Dec 2026 spills into Jan 2027', () {
      final weeks = monthGrid(2026, 12);
      expect(weeks.length, 5);
      expect(weeks.first.first.date, DateTime(2026, 11, 30));
      expect(weeks.last.last.date, DateTime(2027, 1, 3));
      expect(
        weeks.expand((w) => w).where((c) => c.inMonth).length,
        31,
      );
    });

    test('Feb 2027 starts Monday, 28 days: exactly 4 rows, no spill', () {
      final weeks = monthGrid(2027, 2);
      expect(weeks.length, 4);
      expect(weeks.first.first.date, DateTime(2027, 2, 1));
      expect(weeks.first.first.inMonth, isTrue);
      expect(weeks.last.last.date, DateTime(2027, 2, 28));
      expect(weeks.last.last.inMonth, isTrue);
    });

    test('Sunday-first grid shifts the leading pad', () {
      final weeks = monthGrid(2026, 2, firstWeekday: DateTime.sunday);
      // 1 Feb 2026 is a Sunday, so no leading pad.
      expect(weeks.first.first.date, DateTime(2026, 2, 1));
      expect(weeks.first.first.date.weekday, DateTime.sunday);
      expect(weekdayLabels(firstWeekday: DateTime.sunday).first, 'Sun');
      expect(weekdayLabels().first, 'Mon');
    });
  });

  group('audience visibility', () {
    test('admin/principal see every audience', () {
      for (final audience in CalendarEventModel.audiences) {
        expect(isAudienceVisible(audience, 'admin'), isTrue);
        expect(isAudienceVisible(audience, 'principal'), isTrue);
      }
    });

    test('student/teacher/parent see All plus their own audience', () {
      expect(isAudienceVisible('All', 'student'), isTrue);
      expect(isAudienceVisible('Students', 'student'), isTrue);
      expect(isAudienceVisible('Teachers', 'student'), isFalse);
      expect(isAudienceVisible('Parents', 'student'), isFalse);

      expect(isAudienceVisible('Teachers', 'teacher'), isTrue);
      expect(isAudienceVisible('Students', 'teacher'), isFalse);

      expect(isAudienceVisible('Parents', 'parent'), isTrue);
      expect(isAudienceVisible('Teachers', 'parent'), isFalse);
    });

    test('accountant and unknown roles see All only', () {
      expect(isAudienceVisible('All', 'accountant'), isTrue);
      expect(isAudienceVisible('Teachers', 'accountant'), isFalse);
      expect(isAudienceVisible('All', ''), isTrue);
      expect(isAudienceVisible('Students', ''), isFalse);
    });

    test('case and singular spellings are tolerated', () {
      expect(isAudienceVisible('students', 'STUDENT'), isTrue);
      expect(isAudienceVisible('Student', 'student'), isTrue);
      expect(isAudienceVisible('all', 'parent'), isTrue);
    });

    test('visibleEventsForRole filters the list', () {
      final events = [
        event(id: 'a', audience: 'All', start: DateTime(2026, 12, 20)),
        event(id: 'b', audience: 'Teachers', start: DateTime(2026, 12, 20)),
        event(id: 'c', audience: 'Parents', start: DateTime(2026, 12, 20)),
      ];
      expect(
        visibleEventsForRole(events, 'parent').map((e) => e.id),
        ['a', 'c'],
      );
      expect(visibleEventsForRole(events, 'admin').length, 3);
    });
  });

  group('holiday on date / events on date / upcoming', () {
    final events = [
      event(
        id: 'h1',
        title: 'Winter Break',
        eventType: 'holiday',
        start: DateTime(2026, 12, 25),
        end: DateTime(2027, 1, 2),
      ),
      event(
        id: 'x1',
        title: 'Term Exam',
        eventType: 'exam',
        start: DateTime(2026, 12, 20),
        end: DateTime(2026, 12, 22),
      ),
      event(id: 'e1', title: 'Sports Day', start: DateTime(2026, 12, 15)),
    ];

    test('multi-day holiday covers its whole range inclusive', () {
      expect(isHolidayOnDate(events, DateTime(2026, 12, 25)), isTrue);
      expect(isHolidayOnDate(events, DateTime(2026, 12, 31)), isTrue);
      expect(isHolidayOnDate(events, DateTime(2027, 1, 2)), isTrue);
      expect(isHolidayOnDate(events, DateTime(2026, 12, 24)), isFalse);
      expect(isHolidayOnDate(events, DateTime(2027, 1, 3)), isFalse);
      expect(
          holidayOnDate(events, DateTime(2026, 12, 28))?.title, 'Winter Break');
    });

    test('exam/event days are not holidays', () {
      expect(isHolidayOnDate(events, DateTime(2026, 12, 21)), isFalse);
      expect(isHolidayOnDate(events, DateTime(2026, 12, 15)), isFalse);
      expect(eventsOnDate(events, DateTime(2026, 12, 21)).single.id, 'x1');
      expect(eventsOnDate(events, DateTime(2026, 12, 16)), isEmpty);
    });

    test('upcoming: ongoing included, finished excluded, soonest first, capped',
        () {
      final many = [
        event(
            id: 'past',
            start: DateTime(2026, 12, 1),
            end: DateTime(2026, 12, 2)),
        event(
            id: 'ongoing',
            start: DateTime(2026, 12, 10),
            end: DateTime(2026, 12, 20)),
        for (var i = 0; i < 6; i++)
          event(id: 'f$i', start: DateTime(2026, 12, 21 + i)),
      ];
      final upcoming = upcomingEvents(many, from: DateTime(2026, 12, 14, 15));
      expect(upcoming.length, 5);
      expect(upcoming.first.id, 'ongoing');
      expect(upcoming.map((e) => e.id), ['ongoing', 'f0', 'f1', 'f2', 'f3']);
    });
  });

  group('leave pre-select mapping (attendance)', () {
    test('approved student leave, unmarked row -> leave', () {
      final status = leavePreselectStatusName(
        personType: 'student',
        alreadyMarked: false,
        hasApprovedLeave: true,
      );
      expect(status, 'leave');
      // The name maps onto the real roster status value.
      expect(AttendanceStatus.values.byName(status!), AttendanceStatus.leave);
    });

    test('already-marked row is never overridden', () {
      expect(
        leavePreselectStatusName(
          personType: 'student',
          alreadyMarked: true,
          hasApprovedLeave: true,
        ),
        isNull,
      );
    });

    test('no approved leave -> no pre-select', () {
      expect(
        leavePreselectStatusName(
          personType: 'student',
          alreadyMarked: false,
          hasApprovedLeave: false,
        ),
        isNull,
      );
    });

    test('staff rows are not pre-selected', () {
      expect(
        leavePreselectStatusName(
          personType: 'staff',
          alreadyMarked: false,
          hasApprovedLeave: true,
        ),
        isNull,
      );
      expect(
        leavePreselectStatusName(
          personType: 'teacher',
          alreadyMarked: false,
          hasApprovedLeave: true,
        ),
        isNull,
      );
    });

    test('approvedStudentLeaveIdsOnDate: approved students covering date only',
        () {
      final applications = [
        leave(
          id: 'a',
          studentId: 's1',
          start: DateTime(2026, 12, 10),
          end: DateTime(2026, 12, 12),
        ),
        leave(
          id: 'b',
          status: 'pending',
          studentId: 's2',
          start: DateTime(2026, 12, 10),
          end: DateTime(2026, 12, 12),
        ),
        leave(
          id: 'c',
          status: 'rejected',
          studentId: 's3',
          start: DateTime(2026, 12, 10),
          end: DateTime(2026, 12, 12),
        ),
        leave(
          id: 'd',
          studentId: 's4',
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 5),
        ),
        leave(
          id: 'e',
          personType: 'teacher',
          start: DateTime(2026, 12, 10),
          end: DateTime(2026, 12, 12),
        ),
      ];
      expect(
        approvedStudentLeaveIdsOnDate(applications, DateTime(2026, 12, 11)),
        {'s1'},
      );
      expect(
        approvedStudentLeaveIdsOnDate(applications, DateTime(2026, 12, 13)),
        isEmpty,
      );
    });
  });

  group('models + setup detection', () {
    test('calendar event JSON round-trip; non-uuid id omitted for insert', () {
      final parsed = CalendarEventModel.fromJson({
        'id': '123e4567-e89b-12d3-a456-426614174000',
        'title': 'Eid Holiday',
        'description': null,
        'event_type': 'holiday',
        'start_date': '2026-12-25',
        'end_date': '2026-12-27',
        'audience': 'All',
        'created_by': '123e4567-e89b-12d3-a456-426614174001',
      });
      expect(parsed.isHoliday, isTrue);
      expect(parsed.startDate, DateTime(2026, 12, 25));
      expect(parsed.toSupabaseJson()['start_date'], '2026-12-25');
      expect(parsed.toSupabaseJson().containsKey('id'), isTrue);

      final uiEvent = event(id: 'ui-1', start: DateTime(2026, 12, 25));
      expect(uiEvent.toSupabaseJson().containsKey('id'), isFalse);
    });

    test('leave JSON round-trip keeps person/status fields', () {
      final parsed = LeaveApplicationModel.fromJson({
        'id': '123e4567-e89b-12d3-a456-426614174000',
        'person_type': 'teacher',
        'student_id': null,
        'teacher_id': '123e4567-e89b-12d3-a456-426614174002',
        'applicant_user_id': '123e4567-e89b-12d3-a456-426614174003',
        'leave_type': 'casual',
        'start_date': '2026-12-10',
        'end_date': '2026-12-10',
        'reason': 'Family work',
        'status': 'pending',
      });
      expect(parsed.personId, '123e4567-e89b-12d3-a456-426614174002');
      expect(parsed.isPending, isTrue);
      expect(parsed.toSupabaseJson()['teacher_id'],
          '123e4567-e89b-12d3-a456-426614174002');
      expect(parsed.toSupabaseJson().containsKey('person_name'), isFalse);
    });

    test('missing Phase 7 table is detected and names phase7_operations.sql',
        () {
      final error = const PostgrestException(
        message:
            "Could not find the table 'public.calendar_events' in the schema cache",
        code: 'PGRST205',
      );
      expect(isPhase7CalendarLeaveSetupMissing(error), isTrue);
      expect(phase7SetupEnglish, contains('supabase/phase7_operations.sql'));
      expect(phase7SetupUrdu, contains('supabase/phase7_operations.sql'));
      final friendly = friendlyError(const Phase7SetupException());
      expect(friendly.message, contains('phase7_operations.sql'));
    });

    test('unrelated errors are not misclassified as Phase 7 setup', () {
      final rls = const PostgrestException(
        message: 'new row violates row-level security policy '
            'for table "leave_applications"',
        code: '42501',
      );
      expect(isPhase7CalendarLeaveSetupMissing(rls), isFalse);
      final phase6 = const PostgrestException(
        message:
            "Could not find the table 'public.classes' in the schema cache",
        code: 'PGRST205',
      );
      expect(isPhase7CalendarLeaveSetupMissing(phase6), isFalse);
      expect(isPhase7CalendarLeaveSetupMissing(null), isFalse);
    });

    test('filterLeaveByStatus tabs', () {
      final applications = [
        leave(
            id: 'a',
            status: 'pending',
            start: DateTime(2026, 12, 10),
            end: DateTime(2026, 12, 10)),
        leave(
            id: 'b',
            status: 'approved',
            start: DateTime(2026, 12, 10),
            end: DateTime(2026, 12, 10)),
        leave(
            id: 'c',
            status: 'rejected',
            start: DateTime(2026, 12, 10),
            end: DateTime(2026, 12, 10)),
      ];
      expect(filterLeaveByStatus(applications, 'all').length, 3);
      expect(filterLeaveByStatus(applications, 'pending').single.id, 'a');
      expect(filterLeaveByStatus(applications, 'APPROVED').single.id, 'b');
    });
  });
}
