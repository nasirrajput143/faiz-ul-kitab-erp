import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';

abstract class TeacherLocalDataSource {
  Future<List<TeacherModel>> getTeachers();
  Future<void> addTeacher(TeacherModel teacher);
  Future<List<TeacherModel>> searchTeachers(String query);
}

class TeacherLocalDataSourceImpl implements TeacherLocalDataSource {
  final List<TeacherModel> _teachers = [
    TeacherModel(
      id: 't_1',
      name: 'Qari Abdul Majid',
      employeeId: 'EMP-001',
      designation: 'Head Qari',
      department: 'Hifz Department',
      phone: '+92 300 1112233',
      qualification: 'Shahadat-ul-Aalamia / Hafiz-e-Quran',
      joiningDate: DateTime(2018, 5, 12),
      status: 'Active',
    ),
    TeacherModel(
      id: 't_2',
      name: 'Maulana Usama Rizvi',
      employeeId: 'EMP-002',
      designation: 'Senior Lecturer',
      department: 'Dars-e-Nizami',
      phone: '+92 301 4445566',
      qualification: 'Dars-e-Nizami (Wafaqul Madaris)',
      joiningDate: DateTime(2020, 8, 1),
      status: 'Active',
    ),
    TeacherModel(
      id: 't_3',
      name: 'Qari Tariq Mehmood',
      employeeId: 'EMP-003',
      designation: 'Tajweed Specialist',
      department: 'Tajweed & Qiraat',
      phone: '+92 302 7778899',
      qualification: 'Qiraat Ashara / Hafiz',
      joiningDate: DateTime(2021, 3, 15),
      status: 'Active',
    ),
  ];

  @override
  Future<List<TeacherModel>> getTeachers() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return List.unmodifiable(_teachers);
  }

  @override
  Future<void> addTeacher(TeacherModel teacher) async {
    await Future.delayed(const Duration(milliseconds: 200));
    _teachers.add(teacher);
  }

  @override
  Future<List<TeacherModel>> searchTeachers(String query) async {
    await Future.delayed(const Duration(milliseconds: 150));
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
