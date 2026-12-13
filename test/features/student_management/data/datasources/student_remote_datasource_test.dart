import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

void main() {
  late StudentRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = StudentRemoteDataSourceImpl();
  });

  test('should return default student models from remote data source', () async {
    final result = await remoteDataSource.getStudents();
    expect(result.length, equals(3));
    expect(result.first.fullName, equals('Muhammad Ali'));
  });

  test('should add new student model to remote data source', () async {
    final newStudent = StudentModel(
      id: 'std_rem_4',
      rollNumber: 'FK-2026-004',
      fullName: 'Ibrahim Khalil',
      fatherName: 'Khalil Ahmad',
      gradeOrDepartment: 'Hifz-ul-Quran (Class 5B)',
      isHifzStudent: true,
      guardianPhone: '+92 300 0000000',
      admissionDate: DateTime.now(),
      isActive: true,
    );

    await remoteDataSource.addStudent(newStudent);
    final result = await remoteDataSource.getStudents();

    expect(result.length, equals(4));
    expect(result.last.fullName, equals('Ibrahim Khalil'));
  });
}
