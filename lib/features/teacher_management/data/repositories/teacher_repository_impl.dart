import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_local_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/repositories/teacher_repository.dart';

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
    final isOnline = await networkInfo?.isConnected ?? (remoteDataSource != null);
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteTeachers = await remoteDataSource!.getTeachers();
        return remoteTeachers;
      } catch (_) {
        return await localDataSource.getTeachers();
      }
    }
    return await localDataSource.getTeachers();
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

    final isOnline = await networkInfo?.isConnected ?? (remoteDataSource != null);
    if (isOnline && remoteDataSource != null) {
      // Direct remote save — errors are propagated so UI is aware of database failures
      await remoteDataSource!.addTeacher(model);
    }
    await localDataSource.addTeacher(model);
  }

  @override
  Future<List<Teacher>> searchTeachers(String query) async {
    final isOnline = await networkInfo?.isConnected ?? (remoteDataSource != null);
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteResults = await remoteDataSource!.searchTeachers(query);
        return remoteResults;
      } catch (_) {
        return await localDataSource.searchTeachers(query);
      }
    }
    return await localDataSource.searchTeachers(query);
  }
}
