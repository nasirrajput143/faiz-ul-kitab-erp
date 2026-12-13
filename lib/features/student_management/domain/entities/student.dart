import 'package:equatable/equatable.dart';

class Student extends Equatable {
  final String id;
  final String rollNumber;
  final String fullName;
  final String fatherName;
  final String gradeOrDepartment;
  final bool isHifzStudent;
  final String guardianPhone;
  final DateTime admissionDate;
  final bool isActive;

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
  });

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
      ];
}
