import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';

abstract class TeacherState extends Equatable {
  const TeacherState();

  @override
  List<Object?> get props => [];
}

class TeacherInitial extends TeacherState {}

class TeacherLoading extends TeacherState {}

class TeacherLoaded extends TeacherState {
  final List<Teacher> teachers;
  const TeacherLoaded(this.teachers);

  @override
  List<Object?> get props => [teachers];
}

class TeacherOnboardingSuccess extends TeacherState {
  final String message;
  const TeacherOnboardingSuccess(this.message);

  @override
  List<Object?> get props => [message];
}

class TeacherError extends TeacherState {
  final String message;
  const TeacherError(this.message);

  @override
  List<Object?> get props => [message];
}
