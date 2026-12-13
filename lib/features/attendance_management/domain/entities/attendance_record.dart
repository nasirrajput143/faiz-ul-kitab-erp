import 'package:equatable/equatable.dart';

enum AttendanceStatus { present, absent, late, leave }

class AttendanceRecord extends Equatable {
  final String id;
  final String personId;
  final String name;
  final String rollOrEmployeeNumber;
  final String type; // 'student' or 'staff'
  final DateTime date;
  final AttendanceStatus status;
  final String departmentOrGrade;

  const AttendanceRecord({
    required this.id,
    required this.personId,
    required this.name,
    required this.rollOrEmployeeNumber,
    required this.type,
    required this.date,
    required this.status,
    required this.departmentOrGrade,
  });

  AttendanceRecord copyWith({
    String? id,
    String? personId,
    String? name,
    String? rollOrEmployeeNumber,
    String? type,
    DateTime? date,
    AttendanceStatus? status,
    String? departmentOrGrade,
  }) {
    return AttendanceRecord(
      id: id ?? this.id,
      personId: personId ?? this.personId,
      name: name ?? this.name,
      rollOrEmployeeNumber: rollOrEmployeeNumber ?? this.rollOrEmployeeNumber,
      type: type ?? this.type,
      date: date ?? this.date,
      status: status ?? this.status,
      departmentOrGrade: departmentOrGrade ?? this.departmentOrGrade,
    );
  }

  @override
  List<Object?> get props => [
        id,
        personId,
        name,
        rollOrEmployeeNumber,
        type,
        date,
        status,
        departmentOrGrade,
      ];
}
