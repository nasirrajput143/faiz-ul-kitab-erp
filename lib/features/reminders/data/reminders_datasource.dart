import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/leave_application_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/datasources/calendar_leave_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/domain/calendar_leave_logic.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/parent_portal/domain/portal_home_logic.dart';
import 'package:faiz_ul_kitab/features/reminders/domain/reminder_logic.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';

/// Phase 8E Reminder Center data access (admin/principal screen).
///
/// Every section loads independently: before supabase/phase8_daily.sql
/// runs, the library section reports the Urdu setup message naming
/// that file and "queue push" throws [Phase8SetupException.push],
/// while absentees/fees/leave/events (existing tables) keep working.
/// The same isolation applies to Phase 7 calendar/leave and to plain
/// offline errors — one failed section never blanks the center.
abstract class RemindersDataSource {
  Future<ReminderCenterData> loadReminderCenter({DateTime? today});

  /// Inserts one 'queued' row into the Phase 8 `notifications` table.
  /// Throws [Phase8SetupException.push] when the table does not exist
  /// yet (push not configured / phase8_daily.sql not run).
  Future<void> queuePush(ReminderItem item);
}

class RemindersDataSourceImpl implements RemindersDataSource {
  final SupabaseClientService? supabaseService;
  final AttendanceRemoteDataSource _attendance;
  final FinanceRemoteDataSource _finance;
  final CalendarLeaveRemoteDataSource _calendarLeave;
  final StudentRemoteDataSource _students;

  RemindersDataSourceImpl({
    this.supabaseService,
    AttendanceRemoteDataSource? attendance,
    FinanceRemoteDataSource? finance,
    CalendarLeaveRemoteDataSource? calendarLeave,
    StudentRemoteDataSource? students,
  })  : _attendance = attendance ?? AttendanceRemoteDataSourceImpl(),
        _finance = finance ?? FinanceRemoteDataSourceImpl(),
        _calendarLeave = calendarLeave ?? CalendarLeaveRemoteDataSourceImpl(),
        _students = students ?? StudentRemoteDataSourceImpl();

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  @override
  Future<ReminderCenterData> loadReminderCenter({DateTime? today}) async {
    final day = dateOnly(today ?? DateTime.now());
    final errors = <String, String>{};

    Future<T> section<T>(
      String key,
      Future<T> Function() load,
      T fallback,
    ) async {
      try {
        return await load();
      } catch (e) {
        errors[key] = _sectionMessage(e);
        return fallback;
      }
    }

    final students = await section(
      'students',
      () => _students.getStudents(),
      const <StudentModel>[],
    );
    final attendance = await section(
      'absentees',
      () => _attendance.getAttendanceHistory(
        type: 'student',
        startDate: day,
        endDate: day,
      ),
      const <AttendanceRecordModel>[],
    );
    final vouchers = await section(
      'fees',
      () => _finance.getFeeVouchers(),
      const <FeeVoucherModel>[],
    );
    final leave = await section(
      'leave',
      () => _calendarLeave.getLeaveApplications(),
      const <LeaveApplicationModel>[],
    );
    final events = await section(
      'events',
      () => _calendarLeave.getEvents(
        from: day,
        to: day.add(const Duration(days: 14)),
      ),
      const <CalendarEventModel>[],
    );
    // Approved leave today suppresses absentee reminders; if Phase 7
    // is not set up this is simply empty (absentees still show).
    final approvedLeaveIds = await section(
      'approvedLeave',
      () => _calendarLeave.getApprovedStudentLeaveIdsOnDate(day),
      const <String>{},
    );
    if (errors.containsKey('approvedLeave')) {
      // Not a visible section; the leave/events errors already carry
      // the setup message when Phase 7 is missing.
      errors.remove('approvedLeave');
    }
    final libraryRows = await section(
      'library',
      _loadLibraryRows,
      const <LibraryOverdueRow>[],
    );

    return buildReminderCenter(
      attendanceToday: attendance,
      vouchers: vouchers,
      leaveApplications: leave,
      libraryRows: libraryRows,
      events: events,
      students: students,
      today: day,
      approvedLeaveStudentIds: approvedLeaveIds,
      sectionErrors: errors,
    );
  }

  /// library_issues + book titles. The table only exists after
  /// phase8_daily.sql; a missing table becomes the section's Urdu
  /// setup message via [_sectionMessage].
  Future<List<LibraryOverdueRow>> _loadLibraryRows() async {
    final data = await _client
        .from('library_issues')
        .select()
        .isFilter('returned_at', null)
        .order('due_date')
        .limit(1000);
    final rows = (data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    if (rows.isEmpty) return const [];

    // Book titles are display-only; a failure here (e.g. books table
    // lagging behind issues) must not hide overdue loans.
    var titles = const <String, String>{};
    try {
      final bookIds = {
        for (final row in rows)
          if ((row['book_id']?.toString() ?? '').isNotEmpty)
            row['book_id'].toString(),
      }.toList();
      if (bookIds.isNotEmpty) {
        final books = await _client
            .from('library_books')
            .select('id, title')
            .inFilter('id', bookIds);
        titles = {
          for (final book in books as List)
            (book as Map)['id'].toString(): book['title']?.toString() ?? '',
        };
      }
    } catch (_) {
      titles = const {};
    }
    return [
      for (final row in rows)
        LibraryOverdueRow.fromJson(row, bookTitlesById: titles),
    ];
  }

  @override
  Future<void> queuePush(ReminderItem item) async {
    try {
      await _client.from('notifications').insert(notificationPayloadFor(item));
    } catch (e) {
      if (isPhase8SetupMissing(e)) {
        throw const Phase8SetupException.push();
      }
      rethrow;
    }
  }

  static String _sectionMessage(Object error) {
    if (isPhase8SetupMissing(error)) {
      return '$phase8SetupUrdu\n$phase8SetupEnglish';
    }
    if (isPhase7CalendarLeaveSetupMissing(error)) {
      return '$phase7SetupUrdu\n$phase7SetupEnglish';
    }
    return friendlyErrorMessage(error, action: 'load reminders');
  }
}
