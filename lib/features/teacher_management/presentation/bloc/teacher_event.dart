import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';

abstract class TeacherEvent extends Equatable {
  const TeacherEvent();

  @override
  List<Object?> get props => [];
}

class LoadTeachers extends TeacherEvent {}

class SearchTeachersEvent extends TeacherEvent {
  final String query;
  const SearchTeachersEvent(this.query);

  @override
  List<Object?> get props => [query];
}

class AddTeacherEvent extends TeacherEvent {
  final Teacher teacher;
  const AddTeacherEvent(this.teacher);

  @override
  List<Object?> get props => [teacher];
}
