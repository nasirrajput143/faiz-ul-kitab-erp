import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';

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
  });

  factory StudentModel.fromJson(Map<String, dynamic> json) {
    final gradeDept = json['grade_or_department'] as String? ?? '';
    final isHifzRaw = json['is_hifz_student'] as bool? ?? false;
    final isHifz = isHifzRaw ||
        gradeDept.trim().toLowerCase().contains('hifz') ||
        gradeDept.contains('حفظ');

    return StudentModel(
      id: json['id'] as String? ?? '',
      rollNumber: json['roll_number'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      fatherName: json['father_name'] as String? ?? '',
      gradeOrDepartment: gradeDept,
      isHifzStudent: isHifz,
      guardianPhone: json['guardian_phone'] as String? ?? '',
      admissionDate: json['admission_date'] != null
          ? DateTime.parse(json['admission_date'] as String)
          : DateTime.now(),
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    final isHifz = isHifzStudent ||
        gradeOrDepartment.trim().toLowerCase().contains('hifz') ||
        gradeOrDepartment.contains('حفظ');
    return {
      'id': id,
      'roll_number': rollNumber,
      'full_name': fullName,
      'father_name': fatherName,
      'grade_or_department': gradeOrDepartment,
      'is_hifz_student': isHifz,
      'guardian_phone': guardianPhone,
      'admission_date': admissionDate.toIso8601String(),
      'is_active': isActive,
    };
  }

  Map<String, dynamic> toSupabaseJson() {
    final isHifz = isHifzStudent ||
        gradeOrDepartment.trim().toLowerCase().contains('hifz') ||
        gradeOrDepartment.contains('حفظ');
    final map = <String, dynamic>{
      'roll_number': rollNumber,
      'full_name': fullName,
      'father_name': fatherName,
      'grade_or_department': gradeOrDepartment,
      'is_hifz_student': isHifz,
      'guardian_phone': guardianPhone,
      'admission_date': admissionDate.toIso8601String(),
      'is_active': isActive,
    };
    final uuidRegex = RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
    if (uuidRegex.hasMatch(id)) {
      map['id'] = id;
    }
    return map;
  }
}
