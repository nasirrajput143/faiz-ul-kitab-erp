import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';

abstract class StudentRepository {
  Future<List<Student>> getStudents();
  Future<Student?> getStudentById(String id);
  Future<void> addStudent(Student student);
  Future<Student> updateStudent(Student student);
}
