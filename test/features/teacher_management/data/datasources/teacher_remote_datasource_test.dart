import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';

void main() {
  late TeacherRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = TeacherRemoteDataSourceImpl();
  });

  test('should return default teacher models from remote data source', () async {
    final result = await remoteDataSource.getTeachers();
    expect(result.length, equals(2));
    expect(result.first.name, equals('Qari Abdul Majid'));
  });

  test('should add new teacher model to remote data source', () async {
    final newTeacher = TeacherModel(
      id: 'tch_rem_3',
      name: 'Maulana Hassan',
      employeeId: 'TCH-2026-03',
      designation: 'Instructor',
      department: 'Hifz Department',
      phone: '+92 300 9998877',
      qualification: 'Hafiz',
      joiningDate: DateTime.now(),
      status: 'Active',
    );

    await remoteDataSource.addTeacher(newTeacher);
    final result = await remoteDataSource.getTeachers();

    expect(result.length, equals(3));
    expect(result.last.name, equals('Maulana Hassan'));
  });

  test('should search teachers by query in remote data source', () async {
    final result = await remoteDataSource.searchTeachers('Abdul');
    expect(result.length, equals(1));
    expect(result.first.name, contains('Abdul'));
  });
}
