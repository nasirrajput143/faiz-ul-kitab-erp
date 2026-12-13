import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';

abstract class TeacherRemoteDataSource {
  Future<List<TeacherModel>> getTeachers();
  Future<TeacherModel?> getTeacherByUserId(String userId);
  Future<TeacherModel?> getTeacherByEmail(String email);
  Future<void> addTeacher(TeacherModel teacher);
  Future<List<TeacherModel>> searchTeachers(String query);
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

  @override
  Future<void> addTeacher(TeacherModel teacher) async {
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
}
