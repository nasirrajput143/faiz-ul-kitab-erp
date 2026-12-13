import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';

/// Phase 6a columns on public.students. A save payload always carries
/// them (nulls included, so clearing a field works once the SQL has
/// run); before supabase/phase6a_structure.sql runs, the datasource
/// retries once with these keys stripped — see
/// StudentRemoteDataSourceImpl.
const List<String> studentPhase6Columns = [
  'class_id',
  'section_id',
  'date_of_birth',
  'gender',
  'address',
  'guardian_relation',
  'guardian_phone2',
  'previous_school',
  'b_form_number',
  'photo_path',
];

String? _nullableString(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

class StudentModel extends Student {
  const StudentModel({
    required super.id,
    required super.rollNumber,
    required super.fullName,
    required super.fatherName,
    required super.gradeOrDepartment,
    required super.isHifzStudent,
    required super.guardianPhone,
    required super.admissionDate,
    super.isActive,
    super.classId,
    super.sectionId,
    super.dateOfBirth,
    super.gender,
    super.address,
    super.guardianRelation,
    super.guardianPhone2,
    super.previousSchool,
    super.bFormNumber,
    super.photoPath,
    super.hifzCompletedAt,
    super.hifzSanadNumber,
  });

  factory StudentModel.fromStudent(Student student) {
    return StudentModel(
      id: student.id,
      rollNumber: student.rollNumber,
      fullName: student.fullName,
      fatherName: student.fatherName,
      gradeOrDepartment: student.gradeOrDepartment,
      isHifzStudent: student.isHifzStudent,
      guardianPhone: student.guardianPhone,
      admissionDate: student.admissionDate,
      isActive: student.isActive,
      classId: student.classId,
      sectionId: student.sectionId,
      dateOfBirth: student.dateOfBirth,
      gender: student.gender,
      address: student.address,
      guardianRelation: student.guardianRelation,
      guardianPhone2: student.guardianPhone2,
      previousSchool: student.previousSchool,
      bFormNumber: student.bFormNumber,
      photoPath: student.photoPath,
      hifzCompletedAt: student.hifzCompletedAt,
      hifzSanadNumber: student.hifzSanadNumber,
    );
  }

  factory StudentModel.fromJson(Map<String, dynamic> json) {
    final gradeDept = json['grade_or_department']?.toString() ?? '';
    final isHifzRaw = json['is_hifz_student'] as bool? ?? false;
    final isHifz = isHifzRaw ||
        gradeDept.trim().toLowerCase().contains('hifz') ||
        gradeDept.contains('حفظ');

    return StudentModel(
      id: json['id']?.toString() ?? '',
      rollNumber: json['roll_number']?.toString() ?? '',
      fullName: json['full_name']?.toString() ?? '',
      fatherName: json['father_name']?.toString() ?? '',
      gradeOrDepartment: gradeDept,
      isHifzStudent: isHifz,
      guardianPhone: json['guardian_phone']?.toString() ?? '',
      admissionDate: json['admission_date'] != null
          ? DateTime.parse(json['admission_date'].toString())
          : DateTime.now(),
      isActive: json['is_active'] as bool? ?? true,
      // Phase 6a fields: absent (pre-SQL rows) parse as null.
      classId: _nullableString(json['class_id']),
      sectionId: _nullableString(json['section_id']),
      dateOfBirth: json['date_of_birth'] == null
          ? null
          : DateTime.tryParse(json['date_of_birth'].toString()),
      gender: _nullableString(json['gender']),
      address: _nullableString(json['address']),
      guardianRelation: _nullableString(json['guardian_relation']),
      guardianPhone2: _nullableString(json['guardian_phone2']),
      previousSchool: _nullableString(json['previous_school']),
      bFormNumber: _nullableString(json['b_form_number']),
      photoPath: _nullableString(json['photo_path']),
      // Phase 6c fields: absent (pre-SQL rows) parse as null. Not in
      // the save payload (see Student.hifzCompletedAt).
      hifzCompletedAt: json['hifz_completed_at'] == null
          ? null
          : DateTime.tryParse(json['hifz_completed_at'].toString()),
      hifzSanadNumber: _nullableString(json['hifz_sanad_number']),
    );
  }

  bool get _resolvedIsHifz =>
      isHifzStudent ||
      gradeOrDepartment.trim().toLowerCase().contains('hifz') ||
      gradeOrDepartment.contains('حفظ');

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// The Phase 6a part of the save payload (keys always present so
  /// fields can be cleared; blank strings become null).
  Map<String, dynamic> phase6Json() {
    return {
      'class_id': _nullableString(classId),
      'section_id': _nullableString(sectionId),
      'date_of_birth': dateOfBirth == null ? null : _dateOnly(dateOfBirth!),
      'gender': _nullableString(gender),
      'address': _nullableString(address),
      'guardian_relation': _nullableString(guardianRelation),
      'guardian_phone2': _nullableString(guardianPhone2),
      'previous_school': _nullableString(previousSchool),
      'b_form_number': _nullableString(bFormNumber),
      'photo_path': _nullableString(photoPath),
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'roll_number': rollNumber,
      'full_name': fullName,
      'father_name': fatherName,
      'grade_or_department': gradeOrDepartment,
      'is_hifz_student': _resolvedIsHifz,
      'guardian_phone': guardianPhone,
      'admission_date': admissionDate.toIso8601String(),
      'is_active': isActive,
      ...phase6Json(),
    };
  }

  Map<String, dynamic> toSupabaseJson() {
    final map = <String, dynamic>{
      'roll_number': rollNumber,
      'full_name': fullName,
      'father_name': fatherName,
      'grade_or_department': gradeOrDepartment,
      'is_hifz_student': _resolvedIsHifz,
      'guardian_phone': guardianPhone,
      'admission_date': admissionDate.toIso8601String(),
      'is_active': isActive,
      ...phase6Json(),
    };
    final uuidRegex = RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
    if (uuidRegex.hasMatch(id)) {
      map['id'] = id;
    }
    return map;
  }
}
