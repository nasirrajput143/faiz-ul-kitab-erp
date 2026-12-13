import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/repositories/teacher_repository.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_event.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_state.dart';

class TeacherBloc extends Bloc<TeacherEvent, TeacherState> {
  final TeacherRepository repository;

  TeacherBloc({required this.repository}) : super(TeacherInitial()) {
    on<LoadTeachers>(_onLoadTeachers);
    on<SearchTeachersEvent>(_onSearchTeachers);
    on<AddTeacherEvent>(_onAddTeacher);
  }

  void _onLoadTeachers(LoadTeachers event, Emitter<TeacherState> emit) async {
    emit(TeacherLoading());
    try {
      final teachers = await repository.getTeachers();
      emit(TeacherLoaded(teachers));
    } catch (e) {
      emit(TeacherError(friendlyErrorMessage(e, action: 'load teachers')));
    }
  }

  void _onSearchTeachers(
      SearchTeachersEvent event, Emitter<TeacherState> emit) async {
    emit(TeacherLoading());
    try {
      final teachers = await repository.searchTeachers(event.query);
      emit(TeacherLoaded(teachers));
    } catch (e) {
      emit(TeacherError(friendlyErrorMessage(e, action: 'search teachers')));
    }
  }

  void _onAddTeacher(AddTeacherEvent event, Emitter<TeacherState> emit) async {
    emit(TeacherLoading());
    try {
      await repository.addTeacher(event.teacher);
      emit(const TeacherOnboardingSuccess(
          'Faculty member onboarded successfully!'));
    } catch (e) {
      emit(TeacherError(friendlyErrorMessage(e, action: 'add the teacher')));
    }
  }
}
