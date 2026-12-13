import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/repositories/student_repository.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_event.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_state.dart';

class StudentBloc extends Bloc<StudentEvent, StudentState> {
  final StudentRepository repository;
  List<Student> _allStudents = [];

  StudentBloc({required this.repository}) : super(StudentInitial()) {
    on<LoadStudents>(_onLoadStudents);
    on<SearchStudents>(_onSearchStudents);
    on<SubmitStudentAdmission>(_onSubmitStudentAdmission);
  }

  void _onLoadStudents(LoadStudents event, Emitter<StudentState> emit) async {
    emit(StudentLoading());
    try {
      _allStudents = await repository.getStudents();
      emit(StudentLoaded(
        students: _allStudents,
        filteredStudents: _allStudents,
      ));
    } catch (e) {
      emit(StudentError(friendlyErrorMessage(e, action: 'load students')));
    }
  }

  void _onSearchStudents(SearchStudents event, Emitter<StudentState> emit) {
    if (state is StudentLoaded) {
      final query = event.query.toLowerCase().trim();
      final filtered = _allStudents.where((student) {
        return student.fullName.toLowerCase().contains(query) ||
            student.rollNumber.toLowerCase().contains(query) ||
            student.fatherName.toLowerCase().contains(query) ||
            student.gradeOrDepartment.toLowerCase().contains(query);
      }).toList();

      emit(StudentLoaded(
        students: _allStudents,
        filteredStudents: filtered,
      ));
    }
  }

  void _onSubmitStudentAdmission(
      SubmitStudentAdmission event, Emitter<StudentState> emit) async {
    emit(StudentLoading());
    try {
      await repository.addStudent(event.student);
      _allStudents = await repository.getStudents();
      emit(StudentAdmissionSuccess(event.student));
    } catch (e) {
      emit(StudentError(
          friendlyErrorMessage(e, action: 'submit the admission')));
    }
  }
}
