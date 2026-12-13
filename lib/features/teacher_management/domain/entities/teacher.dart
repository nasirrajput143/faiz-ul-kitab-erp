import 'package:equatable/equatable.dart';

class Teacher extends Equatable {
  final String id;
  final String name;
  final String employeeId;
  final String designation;
  final String department;
  final String phone;
  final String qualification;
  final DateTime joiningDate;
  final String status; // Active, On Leave, Resigned

  const Teacher({
    required this.id,
    required this.name,
    required this.employeeId,
    required this.designation,
    required this.department,
    required this.phone,
    required this.qualification,
    required this.joiningDate,
    required this.status,
  });

  @override
  List<Object?> get props => [
        id,
        name,
        employeeId,
        designation,
        department,
        phone,
        qualification,
        joiningDate,
        status,
      ];
}
