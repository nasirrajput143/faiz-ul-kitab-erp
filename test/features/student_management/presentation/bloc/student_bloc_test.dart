import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_local_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/repositories/student_repository_impl.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_bloc.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_event.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_state.dart';

void main() {
  late StudentBloc studentBloc;
  late StudentRepositoryImpl repository;

  setUp(() {
    // Local store starts empty in Phase 1 (no demo seed); seed it
    // explicitly for this bloc test.
    repository = StudentRepositoryImpl(
      localDataSource: StudentLocalDataSourceImpl(initialStudents: [
        for (var i = 1; i <= 3; i++)
          StudentModel(
            id: 'st_$i',
            rollNumber: 'FK-10$i',
            fullName: 'Student $i',
            fatherName: 'Father $i',
            gradeOrDepartment: 'Hifz Department',
            isHifzStudent: true,
            guardianPhone: '+92 300 000000$i',
            admissionDate: DateTime(2025, 9, i),
          ),
      ]),
    );
    studentBloc = StudentBloc(repository: repository);
  });

  tearDown(() {
    studentBloc.close();
  });

  test('initial state should be StudentInitial', () {
    expect(studentBloc.state, equals(StudentInitial()));
  });

  test('should emit [StudentLoading, StudentLoaded] when LoadStudents is added',
      () async {
    final expectedStates = [
      StudentLoading(),
      isA<StudentLoaded>().having(
        (state) => state.students.length,
        'students count',
        equals(3),
      ),
    ];

    expectLater(studentBloc.stream, emitsInOrder(expectedStates));

    studentBloc.add(LoadStudents());
  });

  test('should submit student admission and emit StudentAdmissionSuccess',
      () async {
    final newStudent = Student(
      id: 'st_999',
      rollNumber: 'FK-999',
      fullName: 'Hamza Khan',
      fatherName: 'Bilal Khan',
      gradeOrDepartment: 'Hifz Dept',
      isHifzStudent: true,
      guardianPhone: '+92 300 9999999',
      admissionDate: DateTime.now(),
    );

    final expectedStates = [
      StudentLoading(),
      isA<StudentAdmissionSuccess>().having(
        (state) => state.newStudent.fullName,
        'fullName',
        equals('Hamza Khan'),
      ),
    ];

    expectLater(studentBloc.stream, emitsInOrder(expectedStates));

    studentBloc.add(SubmitStudentAdmission(newStudent));
  });
}
