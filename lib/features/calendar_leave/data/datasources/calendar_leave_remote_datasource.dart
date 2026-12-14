import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/leave_application_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/domain/calendar_leave_logic.dart';

/// A selectable person for the admin leave-apply picker (and for a
/// parent's linked children).
class LeavePersonOption {
  final String id;
  final String name;

  /// Roll number (student) / employee id (teacher), may be empty.
  final String code;
  final String personType; // 'student' | 'teacher'

  const LeavePersonOption({
    required this.id,
    required this.name,
    this.code = '',
    required this.personType,
  });

  String get label => code.isEmpty ? name : '$name ($code)';
}

/// Who the signed-in user can apply leave for without picking from the
/// whole madrasa: themself (teacher/student) or their linked children
/// (parent). [options] empty + [unresolvedReason] set means the login
/// is not linked to any student/teacher record — the UI shows that
/// honestly instead of guessing.
class SelfLeaveTarget {
  final List<LeavePersonOption> options;
  final String? unresolvedReason;

  const SelfLeaveTarget({required this.options, this.unresolvedReason});

  bool get isResolved => options.isNotEmpty;
}

abstract class CalendarLeaveRemoteDataSource {
  Future<List<CalendarEventModel>> getEvents({DateTime? from, DateTime? to});
  Future<void> createEvent(CalendarEventModel event);
  Future<void> updateEvent(CalendarEventModel event);
  Future<void> deleteEvent(String id);

  /// All applications RLS lets the caller see, newest first, with
  /// [LeaveApplicationModel.personName] resolved.
  Future<List<LeaveApplicationModel>> getLeaveApplications();
  Future<void> createLeaveApplication(LeaveApplicationModel application);
  Future<void> decideLeaveApplication({
    required String id,
    required String status, // 'approved' | 'rejected'
    String? approverNote,
    String? decidedBy,
  });

  /// Holiday events covering [date] (attendance banner). Throws
  /// [Phase7SetupException] before the Phase 7 SQL runs — callers on
  /// existing screens catch everything and carry on.
  Future<List<CalendarEventModel>> getHolidaysOnDate(DateTime date);

  /// Student ids with approved leave covering [date] (attendance
  /// pre-select). Same setup behaviour as [getHolidaysOnDate].
  Future<Set<String>> getApprovedStudentLeaveIdsOnDate(DateTime date);

  Future<List<LeavePersonOption>> listStudentsForPicker();
  Future<List<LeavePersonOption>> listTeachersForPicker();

  /// Resolves self/children for teacher/student/parent logins via
  /// teachers.user_id / students.user_id / parent_links.
  Future<SelfLeaveTarget> resolveSelfLeaveTarget({
    required String role,
    required String userId,
  });

  String? get currentUserId;
}

/// Calendar & Leave backed by the real Supabase `calendar_events` /
/// `leave_applications` tables (Phase 7 SQL). Missing-table errors are
/// rethrown as [Phase7SetupException] so every screen shows the same
/// Urdu+EN setup message naming supabase/phase7_operations.sql.
class CalendarLeaveRemoteDataSourceImpl
    implements CalendarLeaveRemoteDataSource {
  final SupabaseClientService? supabaseService;

  CalendarLeaveRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      if (isPhase7CalendarLeaveSetupMissing(e)) {
        throw const Phase7SetupException();
      }
      rethrow;
    }
  }

  // -------------------------------------------------------------------------
  // Calendar events
  // -------------------------------------------------------------------------

  @override
  Future<List<CalendarEventModel>> getEvents({DateTime? from, DateTime? to}) {
    return _guard(() async {
      var query = _client.from('calendar_events').select();
      // Overlap window: event ends on/after `from` and starts on/before `to`.
      if (from != null) {
        query = query.gte('end_date', CalendarEventModel.formatDate(from));
      }
      if (to != null) {
        query = query.lte('start_date', CalendarEventModel.formatDate(to));
      }
      final data = await query.order('start_date');
      return (data as List)
          .map((item) => CalendarEventModel.fromJson(
              Map<String, dynamic>.from(item as Map)))
          .toList();
    });
  }

  @override
  Future<void> createEvent(CalendarEventModel event) {
    return _guard(() async {
      await _client.from('calendar_events').insert(event.toSupabaseJson());
    });
  }

  @override
  Future<void> updateEvent(CalendarEventModel event) {
    return _guard(() async {
      if (!isUuidValue(event.id)) {
        throw ArgumentError('Cannot update an event without a valid id.');
      }
      // .select() so an RLS-denied update (0 rows, no PostgREST error)
      // surfaces as a failure instead of looking successful.
      final updated = await _client
          .from('calendar_events')
          .update(event.toSupabaseJson()..remove('id'))
          .eq('id', event.id)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
            'Event was not updated. You may not have permission to edit it.');
      }
    });
  }

  @override
  Future<void> deleteEvent(String id) {
    return _guard(() async {
      if (!isUuidValue(id)) {
        throw ArgumentError('Cannot delete an event without a valid id.');
      }
      final deleted = await _client
          .from('calendar_events')
          .delete()
          .eq('id', id)
          .select('id');
      if ((deleted as List).isEmpty) {
        throw StateError(
            'Event was not deleted. You may not have permission to delete it.');
      }
    });
  }

  @override
  Future<List<CalendarEventModel>> getHolidaysOnDate(DateTime date) async {
    final events = await getEvents(from: date, to: date);
    return events.where((e) => e.isHoliday).toList();
  }

  // -------------------------------------------------------------------------
  // Leave applications
  // -------------------------------------------------------------------------

  @override
  Future<List<LeaveApplicationModel>> getLeaveApplications() {
    return _guard(() async {
      final data = await _client
          .from('leave_applications')
          .select()
          .order('created_at', ascending: false);
      final applications = (data as List)
          .map((item) => LeaveApplicationModel.fromJson(
              Map<String, dynamic>.from(item as Map)))
          .toList();
      return _resolvePersonNames(applications);
    });
  }

  /// Fills personName from students/teachers. Name lookup failures
  /// (RLS hiding a row) leave the name null; the UI falls back to a
  /// generic label rather than failing the whole list.
  Future<List<LeaveApplicationModel>> _resolvePersonNames(
      List<LeaveApplicationModel> applications) async {
    final studentIds = <String>{
      for (final a in applications)
        if (a.studentId != null && isUuidValue(a.studentId!)) a.studentId!,
    };
    final teacherIds = <String>{
      for (final a in applications)
        if (a.teacherId != null && isUuidValue(a.teacherId!)) a.teacherId!,
    };
    final names = <String, String>{};
    try {
      if (studentIds.isNotEmpty) {
        final rows = await _client
            .from('students')
            .select('id, full_name')
            .inFilter('id', studentIds.toList());
        for (final row in rows as List) {
          final map = Map<String, dynamic>.from(row as Map);
          names[map['id'].toString()] = map['full_name']?.toString() ?? '';
        }
      }
      if (teacherIds.isNotEmpty) {
        final rows = await _client
            .from('teachers')
            .select('id, name')
            .inFilter('id', teacherIds.toList());
        for (final row in rows as List) {
          final map = Map<String, dynamic>.from(row as Map);
          names[map['id'].toString()] = map['name']?.toString() ?? '';
        }
      }
    } catch (_) {
      // Names are display-only; never fail the list for them.
    }
    return [
      for (final a in applications)
        a.personId != null && (names[a.personId]?.isNotEmpty ?? false)
            ? a.copyWith(personName: names[a.personId])
            : a,
    ];
  }

  @override
  Future<void> createLeaveApplication(LeaveApplicationModel application) {
    return _guard(() async {
      if (dateOnly(application.endDate)
          .isBefore(dateOnly(application.startDate))) {
        throw const UserFacingException(
          urduMessage: 'اختتامی تاریخ آغاز کی تاریخ سے پہلے نہیں ہو سکتی۔',
          englishMessage: 'End date cannot be before the start date.',
        );
      }
      // Overlap block: same person, pending/approved applications.
      // RLS scopes this read; for an admin applying on behalf it sees
      // everything, for self/parent it sees their own — exactly the
      // applications that could clash.
      final personId = application.personId;
      if (personId != null && isUuidValue(personId)) {
        final column =
            application.personType == 'teacher' ? 'teacher_id' : 'student_id';
        final rows = await _client
            .from('leave_applications')
            .select()
            .eq(column, personId)
            .neq('status', 'rejected');
        final existing = (rows as List)
            .map((item) => LeaveApplicationModel.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList();
        final clash =
            firstOverlap(existing, application.startDate, application.endDate);
        if (clash != null) {
          throw UserFacingException(
            urduMessage: 'ان تاریخوں میں پہلے سے ایک رخصت کی درخواست موجود ہے '
                '(${displayDate(clash.startDate)} تا ${displayDate(clash.endDate)})۔ '
                'براہ کرم مختلف تاریخیں منتخب کریں۔',
            englishMessage:
                'A leave application already exists for these dates '
                '(${displayDate(clash.startDate)} to ${displayDate(clash.endDate)}). '
                'Please choose different dates.',
          );
        }
      }
      await _client
          .from('leave_applications')
          .insert(application.toSupabaseJson());
    });
  }

  @override
  Future<void> decideLeaveApplication({
    required String id,
    required String status,
    String? approverNote,
    String? decidedBy,
  }) {
    return _guard(() async {
      if (!isUuidValue(id)) {
        throw ArgumentError('Cannot decide an application without a valid id.');
      }
      final updated = await _client
          .from('leave_applications')
          .update({
            'status': status.toLowerCase(),
            'approver_note': approverNote,
            if (decidedBy != null && isUuidValue(decidedBy))
              'decided_by': decidedBy,
            'decided_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
            'Application was not updated. Only admin/principal can decide leave.');
      }
    });
  }

  @override
  Future<Set<String>> getApprovedStudentLeaveIdsOnDate(DateTime date) {
    return _guard(() async {
      final day = CalendarEventModel.formatDate(date);
      final rows = await _client
          .from('leave_applications')
          .select('student_id')
          .eq('person_type', 'student')
          .eq('status', 'approved')
          .lte('start_date', day)
          .gte('end_date', day);
      return {
        for (final row in rows as List)
          if ((row as Map)['student_id'] != null) row['student_id'].toString(),
      };
    });
  }

  // -------------------------------------------------------------------------
  // Pickers / self resolution
  // -------------------------------------------------------------------------

  @override
  Future<List<LeavePersonOption>> listStudentsForPicker() async {
    final rows = await _client
        .from('students')
        .select('id, full_name, roll_number')
        .eq('is_active', true)
        .order('full_name');
    return [
      for (final row in rows as List)
        LeavePersonOption(
          id: (row as Map)['id'].toString(),
          name: row['full_name']?.toString() ?? '',
          code: row['roll_number']?.toString() ?? '',
          personType: 'student',
        ),
    ];
  }

  @override
  Future<List<LeavePersonOption>> listTeachersForPicker() async {
    final rows = await _client
        .from('teachers')
        .select('id, name, employee_id')
        .eq('status', 'Active')
        .order('name');
    return [
      for (final row in rows as List)
        LeavePersonOption(
          id: (row as Map)['id'].toString(),
          name: row['name']?.toString() ?? '',
          code: row['employee_id']?.toString() ?? '',
          personType: 'teacher',
        ),
    ];
  }

  @override
  Future<SelfLeaveTarget> resolveSelfLeaveTarget({
    required String role,
    required String userId,
  }) async {
    final r = role.toLowerCase().trim();
    if (!isUuidValue(userId)) {
      return const SelfLeaveTarget(
        options: [],
        unresolvedReason:
            'Your login could not be identified. Please sign in again.',
      );
    }
    switch (r) {
      case 'teacher':
        final rows = await _client
            .from('teachers')
            .select('id, name, employee_id')
            .eq('user_id', userId);
        final options = [
          for (final row in rows as List)
            LeavePersonOption(
              id: (row as Map)['id'].toString(),
              name: row['name']?.toString() ?? '',
              code: row['employee_id']?.toString() ?? '',
              personType: 'teacher',
            ),
        ];
        return SelfLeaveTarget(
          options: options,
          unresolvedReason: options.isEmpty
              ? 'Your login is not linked to a teacher record yet. '
                  'Please ask the administrator to link your account '
                  '(Settings → User Accounts), then try again.'
              : null,
        );
      case 'student':
        final rows = await _client
            .from('students')
            .select('id, full_name, roll_number')
            .eq('user_id', userId);
        final options = [
          for (final row in rows as List)
            LeavePersonOption(
              id: (row as Map)['id'].toString(),
              name: row['full_name']?.toString() ?? '',
              code: row['roll_number']?.toString() ?? '',
              personType: 'student',
            ),
        ];
        return SelfLeaveTarget(
          options: options,
          unresolvedReason: options.isEmpty
              ? 'Your login is not linked to a student record yet. '
                  'Please ask the administrator to link your account '
                  '(Settings → User Accounts), then try again.'
              : null,
        );
      case 'parent':
        final children = await _childrenForParent(userId);
        return SelfLeaveTarget(
          options: children,
          unresolvedReason: children.isEmpty
              ? 'No child is linked to your parent account yet. '
                  'Please ask the administrator to link your child '
                  '(Settings → User Accounts), then try again.'
              : null,
        );
      default:
        return const SelfLeaveTarget(
          options: [],
          unresolvedReason:
              'Leave can be applied by admin/principal, teachers, '
              'students and parents.',
        );
    }
  }

  /// Parent children via parent_links, with the legacy
  /// students.user_id fallback (same rule as the parent portal).
  Future<List<LeavePersonOption>> _childrenForParent(String parentId) async {
    var linkedIds = <String>[];
    var tableMissing = false;
    try {
      final rows = await _client
          .from('parent_links')
          .select('student_id, created_at')
          .eq('parent_user_id', parentId)
          .order('created_at');
      linkedIds = [
        for (final row in rows as List)
          (row as Map)['student_id']?.toString() ?? '',
      ].where((id) => id.isNotEmpty).toList();
    } catch (e) {
      final text = e.toString().toLowerCase();
      if (!text.contains('parent_links')) rethrow;
      tableMissing = true;
    }

    var childIds = linkedIds;
    if (tableMissing || childIds.isEmpty) {
      final rows =
          await _client.from('students').select('id').eq('user_id', parentId);
      childIds = [
        for (final row in rows as List) (row as Map)['id'].toString(),
      ];
    }
    if (childIds.isEmpty) return const [];

    final rows = await _client
        .from('students')
        .select('id, full_name, roll_number')
        .inFilter('id', childIds);
    final byId = <String, LeavePersonOption>{
      for (final row in rows as List)
        (row as Map)['id'].toString(): LeavePersonOption(
          id: row['id'].toString(),
          name: row['full_name']?.toString() ?? '',
          code: row['roll_number']?.toString() ?? '',
          personType: 'student',
        ),
    };
    return [
      for (final id in childIds)
        if (byId[id] != null) byId[id]!,
    ];
  }
}
