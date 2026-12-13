import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';

abstract class TeacherRepository {
  Future<List<Teacher>> getTeachers();
  Future<void> addTeacher(Teacher teacher);
  Future<List<Teacher>> searchTeachers(String query);
  Future<void> updateTeacherStatus(String teacherId, String status);
}
