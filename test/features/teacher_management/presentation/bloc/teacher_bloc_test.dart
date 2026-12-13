import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_local_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/repositories/teacher_repository_impl.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_bloc.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_event.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_state.dart';

void main() {
  late TeacherBloc teacherBloc;
  late TeacherRepositoryImpl repository;

  setUp(() {
    repository = TeacherRepositoryImpl(
      localDataSource: TeacherLocalDataSourceImpl(initialTeachers: [
        for (var i = 1; i <= 3; i++)
          TeacherModel(
            id: 't_$i',
            name: 'Teacher $i',
            employeeId: 'EMP-00$i',
            designation: 'Lecturer',
            department: 'Hifz Department',
            phone: '+92 300 000000$i',
            qualification: 'Hafiz',
            joiningDate: DateTime(2020, 1, i),
            status: 'Active',
          ),
      ]),
    );
    teacherBloc = TeacherBloc(repository: repository);
  });

  tearDown(() {
    teacherBloc.close();
  });

  test('initial state should be TeacherInitial', () {
    expect(teacherBloc.state, equals(TeacherInitial()));
  });

  test('should emit [TeacherLoading, TeacherLoaded] when LoadTeachers is added',
      () async {
    final expectedStates = [
      TeacherLoading(),
      isA<TeacherLoaded>().having(
        (state) => state.teachers.length,
        'teachers count',
        equals(3),
      ),
    ];

    expectLater(teacherBloc.stream, emitsInOrder(expectedStates));

    teacherBloc.add(LoadTeachers());
  });

  test('should register teacher and emit TeacherOnboardingSuccess', () async {
    final teacher = Teacher(
      id: 't_99',
      name: 'Maulana Bilal',
      employeeId: 'EMP-004',
      designation: 'Lecturer',
      department: 'Hifz Department',
      phone: '+92 300 0001122',
      qualification: 'Dars-e-Nizami',
      joiningDate: DateTime.now(),
      status: 'Active',
    );

    final expectedStates = [
      TeacherLoading(),
      isA<TeacherOnboardingSuccess>(),
    ];

    expectLater(teacherBloc.stream, emitsInOrder(expectedStates));

    teacherBloc.add(AddTeacherEvent(teacher));
  });
}
