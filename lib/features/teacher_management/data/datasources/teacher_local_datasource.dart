import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';

abstract class TeacherLocalDataSource {
  Future<List<TeacherModel>> getTeachers();
  Future<void> addTeacher(TeacherModel teacher);
  Future<List<TeacherModel>> searchTeachers(String query);
}

/// In-memory teacher store with NO seed/demo data. See
/// StudentLocalDataSourceImpl for the Phase 1 rationale.
class TeacherLocalDataSourceImpl implements TeacherLocalDataSource {
  final List<TeacherModel> _teachers;

  TeacherLocalDataSourceImpl({List<TeacherModel> initialTeachers = const []})
      : _teachers = List.of(initialTeachers);

  @override
  Future<List<TeacherModel>> getTeachers() async {
    return List.unmodifiable(_teachers);
  }

  @override
  Future<void> addTeacher(TeacherModel teacher) async {
    _teachers.add(teacher);
  }

  @override
  Future<List<TeacherModel>> searchTeachers(String query) async {
    final q = query.toLowerCase().trim();
    if (q.isEmpty) return List.unmodifiable(_teachers);
    return _teachers
        .where((t) =>
            t.name.toLowerCase().contains(q) ||
            t.employeeId.toLowerCase().contains(q) ||
            t.department.toLowerCase().contains(q))
        .toList();
  }
}
