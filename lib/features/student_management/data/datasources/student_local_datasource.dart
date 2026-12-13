import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

abstract class StudentLocalDataSource {
  Future<List<StudentModel>> getStudents();
  Future<void> addStudent(StudentModel student);
  Future<void> updateStudent(StudentModel student);
}

/// In-memory student store with NO seed/demo data.
///
/// Phase 1: the app reads students from Supabase. This local store only
/// exists for tests and for repository constructions without a remote
/// datasource; it starts empty so demo students can never leak into the
/// real app. Tests may pass [initialStudents] to seed it explicitly.
class StudentLocalDataSourceImpl implements StudentLocalDataSource {
  final List<StudentModel> _students;

  StudentLocalDataSourceImpl({List<StudentModel> initialStudents = const []})
      : _students = List.of(initialStudents);

  @override
  Future<List<StudentModel>> getStudents() async {
    return List.unmodifiable(_students);
  }

  @override
  Future<void> addStudent(StudentModel student) async {
    _students.add(student);
  }

  @override
  Future<void> updateStudent(StudentModel student) async {
    final index = _students.indexWhere((s) => s.id == student.id);
    if (index != -1) {
      _students[index] = student;
    }
  }
}
