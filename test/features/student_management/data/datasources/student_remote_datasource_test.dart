import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

/// Phase 1: the remote datasource no longer serves hardcoded demo
/// students. Without an initialized Supabase client every call must
/// fail loudly instead of silently returning fake data.
void main() {
  late StudentRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = StudentRemoteDataSourceImpl();
  });

  test('getStudents throws when Supabase is not initialized (no demo fallback)',
      () async {
    expect(
      () => remoteDataSource.getStudents(),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });

  test('addStudent throws when Supabase is not initialized', () async {
    final student = StudentModel(
      id: 'std_1',
      rollNumber: 'FK-2026-004',
      fullName: 'Ibrahim Khalil',
      fatherName: 'Khalil Ahmad',
      gradeOrDepartment: 'Hifz-ul-Quran (Class 5B)',
      isHifzStudent: true,
      guardianPhone: '+92 300 0000000',
      admissionDate: DateTime.now(),
      isActive: true,
    );
    expect(
      () => remoteDataSource.addStudent(student),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });

  test('getStudentByEmail throws instead of guessing a demo student',
      () async {
    expect(
      () => remoteDataSource.getStudentByEmail('ali@example.com'),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });
}
