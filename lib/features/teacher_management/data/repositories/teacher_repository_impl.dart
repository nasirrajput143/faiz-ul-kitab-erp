import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_local_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/repositories/teacher_repository.dart';

/// Phase 1: remote is the only source of truth when present and its
/// errors propagate. See StudentRepositoryImpl.
class TeacherRepositoryImpl implements TeacherRepository {
  final TeacherLocalDataSource localDataSource;
  final TeacherRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  TeacherRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  @override
  Future<List<Teacher>> getTeachers() async {
    if (remoteDataSource != null) {
      return remoteDataSource!.getTeachers();
    }
    return localDataSource.getTeachers();
  }

  @override
  Future<void> addTeacher(Teacher teacher) async {
    final model = TeacherModel(
      id: teacher.id,
      name: teacher.name,
      employeeId: teacher.employeeId,
      designation: teacher.designation,
      department: teacher.department,
      phone: teacher.phone,
      qualification: teacher.qualification,
      joiningDate: teacher.joiningDate,
      status: teacher.status,
    );
    if (remoteDataSource != null) {
      await remoteDataSource!.addTeacher(model);
      return;
    }
    await localDataSource.addTeacher(model);
  }

  @override
  Future<List<Teacher>> searchTeachers(String query) async {
    if (remoteDataSource != null) {
      return remoteDataSource!.searchTeachers(query);
    }
    return localDataSource.searchTeachers(query);
  }

  @override
  Future<void> updateTeacherStatus(String teacherId, String status) async {
    if (remoteDataSource != null) {
      await remoteDataSource!.updateTeacherStatus(teacherId, status);
      return;
    }
    throw StateError(
        'Teacher status can only be changed against the live database.');
  }
}
