import 'package:equatable/equatable.dart';

class Student extends Equatable {
  final String id;
  final String rollNumber;
  final String fullName;
  final String fatherName;

  /// Legacy free-text grade/department. Since Phase 6a this is kept
  /// synced to the student's class name (see [classId]); it remains
  /// the display fallback when structure is not set up yet.
  final String gradeOrDepartment;
  final bool isHifzStudent;
  final String guardianPhone;
  final DateTime admissionDate;
  final bool isActive;

  // Phase 6a: structure links + richer profile (all optional; null
  // until supabase/phase6a_structure.sql has run and values are set).
  final String? classId;
  final String? sectionId;
  final DateTime? dateOfBirth;
  final String? gender;
  final String? address;
  final String? guardianRelation;
  final String? guardianPhone2;
  final String? previousSchool;
  final String? bFormNumber;

  /// Path inside the private Supabase Storage 'photos' bucket
  /// (e.g. students/<id>.jpg), shown via a signed URL.
  final String? photoPath;

  // Phase 6c Hifz completion (students columns added by
  // supabase/phase6c_exams_hifz.sql). Set only through the Hifz
  // completion action; deliberately NOT part of the normal student
  // save payload so admission/edit keep working before the SQL runs.
  final DateTime? hifzCompletedAt;
  final String? hifzSanadNumber;

  const Student({
    required this.id,
    required this.rollNumber,
    required this.fullName,
    required this.fatherName,
    required this.gradeOrDepartment,
    required this.isHifzStudent,
    required this.guardianPhone,
    required this.admissionDate,
    this.isActive = true,
    this.classId,
    this.sectionId,
    this.dateOfBirth,
    this.gender,
    this.address,
    this.guardianRelation,
    this.guardianPhone2,
    this.previousSchool,
    this.bFormNumber,
    this.photoPath,
    this.hifzCompletedAt,
    this.hifzSanadNumber,
  });

  /// True when any Phase 6a profile/structure value is set — used to
  /// decide whether a pre-SQL save actually dropped information.
  bool get hasPhase6Details =>
      classId != null ||
      sectionId != null ||
      dateOfBirth != null ||
      (gender?.trim().isNotEmpty ?? false) ||
      (address?.trim().isNotEmpty ?? false) ||
      (guardianRelation?.trim().isNotEmpty ?? false) ||
      (guardianPhone2?.trim().isNotEmpty ?? false) ||
      (previousSchool?.trim().isNotEmpty ?? false) ||
      (bFormNumber?.trim().isNotEmpty ?? false) ||
      (photoPath?.trim().isNotEmpty ?? false);

  Student copyWith({
    String? id,
    String? rollNumber,
    String? fullName,
    String? fatherName,
    String? gradeOrDepartment,
    bool? isHifzStudent,
    String? guardianPhone,
    DateTime? admissionDate,
    bool? isActive,
    String? classId,
    String? sectionId,
    DateTime? dateOfBirth,
    String? gender,
    String? address,
    String? guardianRelation,
    String? guardianPhone2,
    String? previousSchool,
    String? bFormNumber,
    String? photoPath,
    DateTime? hifzCompletedAt,
    String? hifzSanadNumber,
  }) {
    return Student(
      id: id ?? this.id,
      rollNumber: rollNumber ?? this.rollNumber,
      fullName: fullName ?? this.fullName,
      fatherName: fatherName ?? this.fatherName,
      gradeOrDepartment: gradeOrDepartment ?? this.gradeOrDepartment,
      isHifzStudent: isHifzStudent ?? this.isHifzStudent,
      guardianPhone: guardianPhone ?? this.guardianPhone,
      admissionDate: admissionDate ?? this.admissionDate,
      isActive: isActive ?? this.isActive,
      classId: classId ?? this.classId,
      sectionId: sectionId ?? this.sectionId,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
      address: address ?? this.address,
      guardianRelation: guardianRelation ?? this.guardianRelation,
      guardianPhone2: guardianPhone2 ?? this.guardianPhone2,
      previousSchool: previousSchool ?? this.previousSchool,
      bFormNumber: bFormNumber ?? this.bFormNumber,
      photoPath: photoPath ?? this.photoPath,
      hifzCompletedAt: hifzCompletedAt ?? this.hifzCompletedAt,
      hifzSanadNumber: hifzSanadNumber ?? this.hifzSanadNumber,
    );
  }

  @override
  List<Object?> get props => [
        id,
        rollNumber,
        fullName,
        fatherName,
        gradeOrDepartment,
        isHifzStudent,
        guardianPhone,
        admissionDate,
        isActive,
        classId,
        sectionId,
        dateOfBirth,
        gender,
        address,
        guardianRelation,
        guardianPhone2,
        previousSchool,
        bFormNumber,
        photoPath,
        hifzCompletedAt,
        hifzSanadNumber,
      ];
}
