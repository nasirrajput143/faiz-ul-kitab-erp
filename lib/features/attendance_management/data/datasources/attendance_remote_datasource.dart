import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

abstract class AttendanceRemoteDataSource {
  Future<List<AttendanceRecordModel>> getDailyRoster(
    DateTime date, {
    String? type,
    String? department,
  });

  Future<void> submitAttendance(List<AttendanceRecordModel> records);

  Future<List<AttendanceRecordModel>> getAttendanceHistory({
    String? personId,
    String? type,
    String? department,
    DateTime? startDate,
    DateTime? endDate,
  });

  Future<List<AttendanceRecordModel>> getAttendanceByDate(DateTime date);
}

/// Attendance backed by the real Supabase `attendance_records` table,
/// with the daily roster built from the real students/teachers tables.
///
/// Phase 1 removed the hardcoded fallback roster that was silently shown
/// on any error or empty result. Errors now propagate to the UI and an
/// empty madrasa shows an empty roster.
class AttendanceRemoteDataSourceImpl implements AttendanceRemoteDataSource {
  final SupabaseClientService? supabaseService;

  AttendanceRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  String _formatDate(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  @override
  Future<List<AttendanceRecordModel>> getDailyRoster(
    DateTime date, {
    String? type,
    String? department,
  }) async {
    final client = _client;
    final dateStr = _formatDate(date);
    final targetType = (type == null || type.isEmpty || type == 'all')
        ? null
        : type.toLowerCase();
    final targetDept =
        (department == null || department.isEmpty || department == 'ALL')
            ? null
            : department;

    // 1. Fetch already recorded attendance records for this date
    var attendanceQuery =
        client.from('attendance_records').select().eq('date', dateStr);
    if (targetType != null) {
      attendanceQuery = attendanceQuery.eq('type', targetType);
    }
    if (targetDept != null) {
      attendanceQuery =
          attendanceQuery.ilike('department_or_grade', '%$targetDept%');
    }

    final existingRows = await attendanceQuery;
    final List<AttendanceRecordModel> existingRecords = (existingRows as List)
        .map((item) => AttendanceRecordModel.fromJson(
            Map<String, dynamic>.from(item as Map)))
        .toList();

    final Map<String, AttendanceRecordModel> existingByPersonId = {
      for (final r in existingRecords) r.personId: r,
    };

    final List<AttendanceRecordModel> fullRoster = [];

    // 2. Fetch active persons from respective tables
    if (targetType == null || targetType == 'student') {
      var studentQuery = client
          .from('students')
          .select('id, full_name, roll_number, grade_or_department, is_active')
          .eq('is_active', true);

      if (targetDept != null) {
        studentQuery =
            studentQuery.ilike('grade_or_department', '%$targetDept%');
      }

      final studentsData =
          await studentQuery.order('roll_number', ascending: true);
      for (final s in (studentsData as List)) {
        final sMap = Map<String, dynamic>.from(s as Map);
        final personId = sMap['id']?.toString() ?? '';
        if (existingByPersonId.containsKey(personId)) {
          fullRoster.add(existingByPersonId[personId]!);
        } else {
          fullRoster.add(AttendanceRecordModel(
            id: '',
            personId: personId,
            name: sMap['full_name']?.toString() ?? '',
            rollOrEmployeeNumber: sMap['roll_number']?.toString() ?? '',
            type: 'student',
            date: date,
            status: AttendanceStatus.present,
            departmentOrGrade: sMap['grade_or_department']?.toString() ?? '',
          ));
        }
      }
    }

    if (targetType == null || targetType == 'staff') {
      var teacherQuery = client
          .from('teachers')
          .select('id, name, employee_id, department, status')
          .eq('status', 'Active');

      if (targetDept != null) {
        teacherQuery = teacherQuery.ilike('department', '%$targetDept%');
      }

      final teachersData =
          await teacherQuery.order('employee_id', ascending: true);
      for (final t in (teachersData as List)) {
        final tMap = Map<String, dynamic>.from(t as Map);
        final personId = tMap['id']?.toString() ?? '';
        if (existingByPersonId.containsKey(personId)) {
          fullRoster.add(existingByPersonId[personId]!);
        } else {
          fullRoster.add(AttendanceRecordModel(
            id: '',
            personId: personId,
            name: tMap['name']?.toString() ?? '',
            rollOrEmployeeNumber: tMap['employee_id']?.toString() ?? '',
            type: 'staff',
            date: date,
            status: AttendanceStatus.present,
            departmentOrGrade: tMap['department']?.toString() ?? '',
          ));
        }
      }
    }

    for (final rec in existingRecords) {
      if (!fullRoster.any((r) => r.personId == rec.personId)) {
        fullRoster.add(rec);
      }
    }

    return fullRoster;
  }

  @override
  Future<void> submitAttendance(List<AttendanceRecordModel> records) async {
    final client = _client;
    if (records.isEmpty) return;

    for (final record in records) {
      final dateStr = _formatDate(record.date);

      final existing = await client
          .from('attendance_records')
          .select('id')
          .eq('person_id', record.personId)
          .eq('date', dateStr)
          .maybeSingle();

      if (existing != null && existing['id'] != null) {
        final existingId = existing['id'].toString();
        await client.from('attendance_records').update({
          'status': record.status.name,
          'name': record.name,
          'roll_or_employee_number': record.rollOrEmployeeNumber,
          'department_or_grade': record.departmentOrGrade,
          'type': record.type,
        }).eq('id', existingId);
      } else {
        await client.from('attendance_records').insert(record.toSupabaseJson());
      }
    }
  }

  @override
  Future<List<AttendanceRecordModel>> getAttendanceHistory({
    String? personId,
    String? type,
    String? department,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    var query = _client.from('attendance_records').select();

    if (personId != null && personId.isNotEmpty) {
      query = query.eq('person_id', personId);
    }
    if (type != null && type.isNotEmpty && type != 'all') {
      query = query.eq('type', type.toLowerCase());
    }
    if (department != null && department.isNotEmpty && department != 'ALL') {
      query = query.ilike('department_or_grade', '%$department%');
    }
    if (startDate != null) {
      query = query.gte('date', _formatDate(startDate));
    }
    if (endDate != null) {
      query = query.lte('date', _formatDate(endDate));
    }

    final data = await query.order('date', ascending: false);
    return (data as List)
        .map((item) => AttendanceRecordModel.fromJson(
            Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<List<AttendanceRecordModel>> getAttendanceByDate(DateTime date) {
    return getDailyRoster(date);
  }
}
