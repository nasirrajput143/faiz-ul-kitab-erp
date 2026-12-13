import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_local_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/repositories/student_repository.dart';

/// Phase 1: when a remote datasource is present it is the only source of
/// truth and its errors propagate to the UI. The local store is used only
/// when no remote datasource was provided (tests). Previously every
/// remote failure silently fell back to demo students.
class StudentRepositoryImpl implements StudentRepository {
  final StudentLocalDataSource localDataSource;
  final StudentRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  StudentRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  StudentModel _toModel(Student student) => StudentModel(
        id: student.id,
        rollNumber: student.rollNumber,
        fullName: student.fullName,
        fatherName: student.fatherName,
        gradeOrDepartment: student.gradeOrDepartment,
        isHifzStudent: student.isHifzStudent,
        guardianPhone: student.guardianPhone,
        admissionDate: student.admissionDate,
        isActive: student.isActive,
      );

  @override
  Future<List<Student>> getStudents() async {
    if (remoteDataSource != null) {
      return remoteDataSource!.getStudents();
    }
    return localDataSource.getStudents();
  }

  @override
  Future<Student?> getStudentById(String id) async {
    if (remoteDataSource != null) {
      return remoteDataSource!.getStudentById(id);
    }
    final localStudents = await localDataSource.getStudents();
    for (final s in localStudents) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Future<void> addStudent(Student student) async {
    final model = _toModel(student);
    if (remoteDataSource != null) {
      await remoteDataSource!.addStudent(model);
      return;
    }
    await localDataSource.addStudent(model);
  }

  @override
  Future<Student> updateStudent(Student student) async {
    final model = _toModel(student);
    if (remoteDataSource != null) {
      return remoteDataSource!.updateStudent(model);
    }
    await localDataSource.updateStudent(model);
    return model;
  }
}
