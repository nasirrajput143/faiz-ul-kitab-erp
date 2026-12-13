import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';

abstract class StudentEvent extends Equatable {
  const StudentEvent();

  @override
  List<Object?> get props => [];
}

class LoadStudents extends StudentEvent {}

class SearchStudents extends StudentEvent {
  final String query;
  const SearchStudents(this.query);

  @override
  List<Object?> get props => [query];
}

class SubmitStudentAdmission extends StudentEvent {
  final Student student;
  const SubmitStudentAdmission(this.student);

  @override
  List<Object?> get props => [student];
}
