import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_local_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/repositories/student_repository.dart';

class StudentRepositoryImpl implements StudentRepository {
  final StudentLocalDataSource localDataSource;
  final StudentRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  StudentRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  @override
  Future<List<Student>> getStudents() async {
    final isOnline = await networkInfo?.isConnected ?? (remoteDataSource != null);
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteStudents = await remoteDataSource!.getStudents();
        return remoteStudents;
      } catch (_) {
        return await localDataSource.getStudents();
      }
    }
    return await localDataSource.getStudents();
  }

  @override
  Future<Student?> getStudentById(String id) async {
    final isOnline = await networkInfo?.isConnected ?? (remoteDataSource != null);
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteStudent = await remoteDataSource!.getStudentById(id);
        if (remoteStudent != null) return remoteStudent;
      } catch (_) {}
    }
    final localStudents = await localDataSource.getStudents();
    try {
      return localStudents.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> addStudent(Student student) async {
    final model = StudentModel(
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

    final isOnline = await networkInfo?.isConnected ?? (remoteDataSource != null);
    if (isOnline && remoteDataSource != null) {
      try {
        await remoteDataSource!.addStudent(model);
      } catch (_) {}
    }
    await localDataSource.addStudent(model);
  }

  @override
  Future<Student> updateStudent(Student student) async {
    final model = StudentModel(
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

    StudentModel updated = model;
    final isOnline = await networkInfo?.isConnected ?? (remoteDataSource != null);
    if (isOnline && remoteDataSource != null) {
      updated = await remoteDataSource!.updateStudent(model);
    }
    await localDataSource.updateStudent(updated);
    return updated;
  }
}
