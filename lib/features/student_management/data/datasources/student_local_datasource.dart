import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

abstract class StudentLocalDataSource {
  Future<List<StudentModel>> getStudents();
  Future<void> addStudent(StudentModel student);
  Future<void> updateStudent(StudentModel student);
}

class StudentLocalDataSourceImpl implements StudentLocalDataSource {
  static final List<StudentModel> _students = [
    StudentModel(
      id: 'st_101',
      rollNumber: 'FK-101',
      fullName: 'Muhammad Ahmed',
      fatherName: 'Tariq Mehmood',
      gradeOrDepartment: 'Hifz Department',
      isHifzStudent: true,
      guardianPhone: '+92 300 1234567',
      admissionDate: DateTime(2025, 9, 1),
    ),
    StudentModel(
      id: 'st_102',
      rollNumber: 'FK-102',
      fullName: 'Abdullah Khan',
      fatherName: 'Zahid Khan',
      gradeOrDepartment: 'Tajweed & Qiraat',
      isHifzStudent: false,
      guardianPhone: '+92 301 7654321',
      admissionDate: DateTime(2025, 9, 5),
    ),
    StudentModel(
      id: 'st_103',
      rollNumber: 'FK-103',
      fullName: 'Umar Farooq',
      fatherName: 'Usman Ali',
      gradeOrDepartment: 'Dars-e-Nizami (Year 1)',
      isHifzStudent: false,
      guardianPhone: '+92 302 9876543',
      admissionDate: DateTime(2025, 9, 10),
    ),
  ];

  @override
  Future<List<StudentModel>> getStudents() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return List.unmodifiable(_students);
  }

  @override
  Future<void> addStudent(StudentModel student) async {
    await Future.delayed(const Duration(milliseconds: 200));
    _students.add(student);
  }

  @override
  Future<void> updateStudent(StudentModel student) async {
    await Future.delayed(const Duration(milliseconds: 100));
    final index = _students.indexWhere((s) => s.id == student.id);
    if (index != -1) {
      _students[index] = student;
    }
  }
}
