import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';

abstract class StudentState extends Equatable {
  const StudentState();

  @override
  List<Object?> get props => [];
}

class StudentInitial extends StudentState {}

class StudentLoading extends StudentState {}

class StudentLoaded extends StudentState {
  final List<Student> students;
  final List<Student> filteredStudents;

  const StudentLoaded({
    required this.students,
    required this.filteredStudents,
  });

  @override
  List<Object?> get props => [students, filteredStudents];
}

class StudentAdmissionSuccess extends StudentState {
  final Student newStudent;
  const StudentAdmissionSuccess(this.newStudent);

  @override
  List<Object?> get props => [newStudent];
}

class StudentError extends StudentState {
  final String message;
  const StudentError(this.message);

  @override
  List<Object?> get props => [message];
}
