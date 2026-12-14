import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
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

  /// Phase 5 duplicate guard: blocks saving when another student
  /// already has this roll number (case-/space-insensitive, matching
  /// the unique index in supabase/phase5_trust_foundation.sql, which is
  /// the backstop if two saves race). [excludeStudentId] is the record
  /// being edited, so keeping your own roll number stays allowed.
  /// A failed check query propagates (fail closed) rather than letting
  /// a possible duplicate through.
  Future<void> _ensureRollNumberAvailable(
    String rollNumber, {
    String? excludeStudentId,
  }) async {
    final roll = rollNumber.trim();
    if (roll.isEmpty) return;
    // Escape LIKE wildcards so a roll like 'FK_1' matches literally.
    final pattern = roll
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final rows = await _client
        .from('students')
        .select('id, full_name, roll_number')
        .ilike('roll_number', pattern)
        .limit(5);
    for (final row in rows as List) {
      final map = Map<String, dynamic>.from(row as Map);
      final existingId = map['id']?.toString() ?? '';
      if (excludeStudentId != null && existingId == excludeStudentId) {
        continue;
      }
      final existingName = map['full_name']?.toString().trim() ?? '';
      throw DuplicateRecordException(
        urduMessage:
            'یہ رول نمبر ($roll) پہلے سے موجود ہے۔ براہ کرم مختلف رول نمبر درج کریں۔',
        englishMessage: existingName.isEmpty
            ? 'Roll number $roll already exists. Please use a different one.'
            : 'Roll number $roll already belongs to $existingName. '
                'Please use a different one.',
      );
    }
  }

  @override
  Future<void> addStudent(StudentModel student) async {
    await _ensureRollNumberAvailable(student.rollNumber);
    try {
      await _client.from('students').insert(student.toSupabaseJson());
      AuditLogger.log(AuditActions.studentCreated, 'student',
          summary:
              'Admitted ${student.fullName} (Roll ${student.rollNumber}, ${student.gradeOrDepartment})');
    } catch (e) {
      if (!isPhase6SetupMissing(e)) rethrow;
      // Phase 6a SQL not run yet: the class/profile columns do not
      // exist. Retry once without them so the admission itself still
      // saves, then surface a notice if details were dropped (same
      // pattern as Hifz remarks in Phase 3).
      final coreOnly = student.toSupabaseJson()
        ..removeWhere((key, _) => studentPhase6Columns.contains(key));
      await _client.from('students').insert(coreOnly);
      AuditLogger.log(AuditActions.studentCreated, 'student',
          summary:
              'Admitted ${student.fullName} (Roll ${student.rollNumber}, ${student.gradeOrDepartment})');
      if (student.hasPhase6Details) {
        throw const StudentDetailsNotSavedException();
      }
    }
  }

  @override
  Future<StudentModel> updateStudent(StudentModel student) async {
    await _ensureRollNumberAvailable(
      student.rollNumber,
      excludeStudentId: student.id,
    );
    final isHifz = student.isHifzStudent ||
        student.gradeOrDepartment.trim().toLowerCase().contains('hifz') ||
        student.gradeOrDepartment.contains('حفظ');

    final payload = <String, dynamic>{
      'roll_number': student.rollNumber,
      'full_name': student.fullName,
      'father_name': student.fatherName,
      'grade_or_department': student.gradeOrDepartment,
      'is_hifz_student': isHifz,
      'guardian_phone': student.guardianPhone,
      'is_active': student.isActive,
      ...student.phase6Json(),
    };

    try {
      final data = await _client
          .from('students')
          .update(payload)
          .eq('id', student.id)
          .select()
          .single();
      AuditLogger.log(AuditActions.studentUpdated, 'student',
          entityId: student.id,
          summary:
              'Updated ${student.fullName} (Roll ${student.rollNumber})${student.isActive ? '' : ' — marked inactive'}');
      return StudentModel.fromJson(Map<String, dynamic>.from(data));
    } catch (e) {
      if (!isPhase6SetupMissing(e)) rethrow;
      // Phase 6a SQL not run yet: retry with core fields only so the
      // edit still saves; notice if profile details were dropped.
      final coreOnly = Map<String, dynamic>.from(payload)
        ..removeWhere((key, _) => studentPhase6Columns.contains(key));
      final data = await _client
          .from('students')
          .update(coreOnly)
          .eq('id', student.id)
          .select()
          .single();
      if (student.hasPhase6Details) {
        throw const StudentDetailsNotSavedException();
      }
      return StudentModel.fromJson(Map<String, dynamic>.from(data));
    }
  }
}

/// The student record saved, but Phase 6a profile/structure details
/// could not be stored because supabase/phase6a_structure.sql has not
/// run yet. Shown as a notice, not a failure of the whole save.
class StudentDetailsNotSavedException extends UserFacingException {
  const StudentDetailsNotSavedException()
      : super(
          urduMessage: 'طالب علم کا ریکارڈ محفوظ ہو گیا ہے، مگر کلاس اور اضافی '
              'تفصیلات محفوظ نہیں ہو سکیں۔ براہ کرم منتظم سے کہیں کہ '
              'Supabase SQL Editor میں supabase/phase6a_structure.sql '
              'فائل چلائیں، پھر یہ تفصیلات دوبارہ درج کریں۔',
          englishMessage:
              'The student record was saved, but the class and extra '
              'profile details could not be stored. Please ask the '
              'administrator to run supabase/phase6a_structure.sql in '
              'the Supabase SQL Editor, then enter those details again.',
        );
}
