import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';

abstract class TeacherRemoteDataSource {
  Future<List<TeacherModel>> getTeachers();
  Future<TeacherModel?> getTeacherByUserId(String userId);
  Future<TeacherModel?> getTeacherByEmail(String email);
  Future<void> addTeacher(TeacherModel teacher);
  Future<List<TeacherModel>> searchTeachers(String query);

  /// Sets `teachers.status` (e.g. 'Active' / 'Inactive').
  Future<void> updateTeacherStatus(String teacherId, String status);
}

/// Teachers backed by the real Supabase `teachers` table.
///
/// Phase 1 removed the hardcoded demo teachers (and the dangerous
/// "default to the first teacher" behaviour in getTeacherByEmail).
/// Errors now propagate to the UI; unknown emails return null.
class TeacherRemoteDataSourceImpl implements TeacherRemoteDataSource {
  final SupabaseClientService? supabaseService;

  TeacherRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  List<TeacherModel> _mapList(dynamic data) {
    return (data as List)
        .map((item) =>
            TeacherModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<List<TeacherModel>> getTeachers() async {
    final data = await _client
        .from('teachers')
        .select()
        .order('joining_date', ascending: false);
    return _mapList(data);
  }

  @override
  Future<TeacherModel?> getTeacherByUserId(String userId) async {
    final query = _client.from('teachers').select();
    final data = isUuidValue(userId)
        ? await query.or('user_id.eq.$userId,id.eq.$userId').maybeSingle()
        : await query.eq('employee_id', userId).maybeSingle();
    if (data == null) return null;
    return TeacherModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  Future<TeacherModel?> getTeacherByEmail(String email) async {
    final profile = await _client
        .from('profiles')
        .select('id')
        .eq('email', email.toLowerCase().trim())
        .maybeSingle();
    if (profile == null) return null;
    final data = await _client
        .from('teachers')
        .select()
        .eq('user_id', profile['id'] as String)
        .maybeSingle();
    if (data == null) return null;
    return TeacherModel.fromJson(Map<String, dynamic>.from(data));
  }

  /// Phase 5 duplicate guard: blocks saving when another teacher
  /// already has this employee ID (case-/space-insensitive, matching
  /// the unique index in supabase/phase5_trust_foundation.sql, which is
  /// the backstop if two saves race). [excludeTeacherId] is for a
  /// future edit form, so keeping your own employee ID stays allowed.
  /// A failed check query propagates (fail closed) rather than letting
  /// a possible duplicate through.
  Future<void> _ensureEmployeeIdAvailable(
    String employeeId, {
    String? excludeTeacherId,
  }) async {
    final id = employeeId.trim();
    if (id.isEmpty) return;
    // Escape LIKE wildcards so an ID like 'EMP_1' matches literally.
    final pattern = id
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final rows = await _client
        .from('teachers')
        .select('id, name, employee_id')
        .ilike('employee_id', pattern)
        .limit(5);
    for (final row in rows as List) {
      final map = Map<String, dynamic>.from(row as Map);
      final existingId = map['id']?.toString() ?? '';
      if (excludeTeacherId != null && existingId == excludeTeacherId) {
        continue;
      }
      final existingName = map['name']?.toString().trim() ?? '';
      throw DuplicateRecordException(
        urduMessage:
            'یہ ملازم نمبر ($id) پہلے سے موجود ہے۔ براہ کرم مختلف نمبر درج کریں۔',
        englishMessage: existingName.isEmpty
            ? 'Employee ID $id already exists. Please use a different one.'
            : 'Employee ID $id already belongs to $existingName. '
                'Please use a different one.',
      );
    }
  }

  @override
  Future<void> addTeacher(TeacherModel teacher) async {
    await _ensureEmployeeIdAvailable(teacher.employeeId);
    // PostgREST insert must throw on failure and never be silently swallowed.
    await _client.from('teachers').insert(teacher.toSupabaseJson());
  }

  @override
  Future<List<TeacherModel>> searchTeachers(String query) async {
    // Strip characters that would break the PostgREST or() filter syntax.
    final q = query.trim().replaceAll(RegExp(r'[,()]'), ' ');
    var request = _client.from('teachers').select();
    if (q.isNotEmpty) {
      request = request.or(
          'name.ilike.%$q%,employee_id.ilike.%$q%,department.ilike.%$q%,designation.ilike.%$q%');
    }
    final data = await request.order('joining_date', ascending: false);
    return _mapList(data);
  }

  @override
  Future<void> updateTeacherStatus(String teacherId, String status) async {
    if (!isUuidValue(teacherId)) {
      throw ArgumentError(
          'Cannot update a teacher without a valid database id.');
    }
    // .select() so an RLS-denied update (0 rows, no PostgREST error)
    // surfaces as a failure instead of looking successful.
    final updated = await _client
        .from('teachers')
        .update({'status': status})
        .eq('id', teacherId)
        .select('id');
    if ((updated as List).isEmpty) {
      throw StateError(
          'Teacher status was not updated. You may not have permission to change it.');
    }
  }
}
