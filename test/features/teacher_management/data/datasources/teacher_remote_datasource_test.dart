import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';

/// Phase 1: no hardcoded demo teachers, and getTeacherByEmail no longer
/// defaults to the first teacher. Uninitialized Supabase fails loudly.
void main() {
  late TeacherRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = TeacherRemoteDataSourceImpl();
  });

  test('getTeachers throws when Supabase is not initialized', () async {
    expect(
      () => remoteDataSource.getTeachers(),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });

  test('addTeacher throws when Supabase is not initialized', () async {
    final teacher = TeacherModel(
      id: 'tch_1',
      name: 'Maulana Hassan',
      employeeId: 'TCH-2026-03',
      designation: 'Instructor',
      department: 'Hifz Department',
      phone: '+92 300 9998877',
      qualification: 'Hafiz',
      joiningDate: DateTime.now(),
      status: 'Active',
    );
    expect(
      () => remoteDataSource.addTeacher(teacher),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });

  test('searchTeachers and getTeacherByEmail throw when not initialized',
      () async {
    expect(
      () => remoteDataSource.searchTeachers('Abdul'),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
    expect(
      () => remoteDataSource.getTeacherByEmail('shafiq@example.com'),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });
}
