import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

abstract class StudentRemoteDataSource {
  Future<List<StudentModel>> getStudents();
  Future<StudentModel?> getStudentById(String id);
  Future<StudentModel?> getStudentByUserId(String userId);
  Future<StudentModel?> getStudentByEmail(String email);
  Future<void> addStudent(StudentModel student);
  Future<StudentModel> updateStudent(StudentModel student);
}

/// Students backed by the real Supabase `students` table.
///
/// Phase 1 removed the hardcoded demo students that were silently shown
/// whenever the query failed or the table was empty. Errors now propagate
/// to the UI and an empty table shows an empty state.
class StudentRemoteDataSourceImpl implements StudentRemoteDataSource {
  final SupabaseClientService? supabaseService;

  StudentRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  @override
  Future<List<StudentModel>> getStudents() async {
    final data = await _client
        .from('students')
        .select()
        .order('admission_date', ascending: false);
    return (data as List<dynamic>)
        .map((item) =>
            StudentModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<StudentModel?> getStudentById(String id) async {
    final query = _client.from('students').select();
    final data = isUuidValue(id)
        ? await query.or('id.eq.$id,roll_number.eq.$id').maybeSingle()
        : await query.eq('roll_number', id).maybeSingle();
    if (data == null) return null;
    return StudentModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  Future<StudentModel?> getStudentByUserId(String userId) async {
    final query = _client.from('students').select();
    final data = isUuidValue(userId)
        ? await query.or('user_id.eq.$userId,id.eq.$userId').maybeSingle()
        : await query.eq('roll_number', userId).maybeSingle();
    if (data == null) return null;
    return StudentModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  Future<StudentModel?> getStudentByEmail(String email) async {
    final profile = await _client
        .from('profiles')
        .select('id')
        .eq('email', email.toLowerCase().trim())
        .maybeSingle();
    if (profile == null) return null;
    final data = await _client
        .from('students')
        .select()
        .eq('user_id', profile['id'] as String)
        .maybeSingle();
    if (data == null) return null;
    return StudentModel.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  Future<void> addStudent(StudentModel student) async {
    await _client.from('students').insert(student.toSupabaseJson());
  }

  @override
  Future<StudentModel> updateStudent(StudentModel student) async {
    final isHifz = student.isHifzStudent ||
        student.gradeOrDepartment.trim().toLowerCase().contains('hifz') ||
        student.gradeOrDepartment.contains('حفظ');

    final data = await _client
        .from('students')
        .update({
          'roll_number': student.rollNumber,
          'full_name': student.fullName,
          'father_name': student.fatherName,
          'grade_or_department': student.gradeOrDepartment,
          'is_hifz_student': isHifz,
          'guardian_phone': student.guardianPhone,
          'is_active': student.isActive,
        })
        .eq('id', student.id)
        .select()
        .single();
    return StudentModel.fromJson(Map<String, dynamic>.from(data));
  }
}
