import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

abstract class StudentRemoteDataSource {
  Future<List<StudentModel>> getStudents();
  Future<StudentModel?> getStudentById(String id);
  Future<StudentModel?> getStudentByUserId(String userId);
  Future<StudentModel?> getStudentByEmail(String email);
  Future<void> addStudent(StudentModel student);
  Future<StudentModel> updateStudent(StudentModel student);
}

class StudentRemoteDataSourceImpl implements StudentRemoteDataSource {
  final SupabaseClientService? supabaseService;

  StudentRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient? get _client {
    if (supabaseService != null && supabaseService!.isInitialized) {
      return supabaseService!.client;
    }
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static final List<StudentModel> _students = [
    StudentModel(
      id: 'std_rem_1',
      rollNumber: 'FK-2026-001',
      fullName: 'Muhammad Ali',
      fatherName: 'Tariq Ali',
      gradeOrDepartment: 'Hifz-ul-Quran (Class 5A)',
      isHifzStudent: true,
      guardianPhone: '+92 300 1234567',
      admissionDate: DateTime(2026, 1, 10),
      isActive: true,
    ),
    StudentModel(
      id: 'std_rem_2',
      rollNumber: 'FK-2026-002',
      fullName: 'Usman Ghani',
      fatherName: 'Ghani Ahmad',
      gradeOrDepartment: 'Dars-e-Nizami (Class 6B)',
      isHifzStudent: false,
      guardianPhone: '+92 301 9876543',
      admissionDate: DateTime(2026, 1, 15),
      isActive: true,
    ),
    StudentModel(
      id: 'std_rem_3',
      rollNumber: 'FK-2026-003',
      fullName: 'Ayesha Siddiqa',
      fatherName: 'Bilal Ahmad',
      gradeOrDepartment: 'Tajweed & Qiraat (Class 4A)',
      isHifzStudent: false,
      guardianPhone: '+92 302 5554433',
      admissionDate: DateTime(2026, 2, 01),
      isActive: true,
    ),
  ];

  @override
  Future<List<StudentModel>> getStudents() async {
    final client = _client;
    if (client != null) {
      try {
        final data = await client
            .from('students')
            .select()
            .order('admission_date', ascending: false);
        final list = (data as List<dynamic>)
            .map((item) => StudentModel.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();
        if (list.isNotEmpty) {
          return list;
        }
      } catch (e) {
        debugPrint('Error fetching students from Supabase: $e');
      }
    }
    await Future.delayed(const Duration(milliseconds: 150));
    return List.from(_students);
  }

  @override
  Future<StudentModel?> getStudentById(String id) async {
    final client = _client;
    if (client != null) {
      try {
        final data = await client
            .from('students')
            .select()
            .or('id.eq.$id,roll_number.eq.$id')
            .maybeSingle();
        if (data != null) {
          return StudentModel.fromJson(Map<String, dynamic>.from(data));
        }
      } catch (e) {
        debugPrint('Error fetching student by ID from Supabase: $e');
      }
    }
    await Future.delayed(const Duration(milliseconds: 100));
    try {
      return _students.firstWhere((element) => element.id == id || element.rollNumber == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<StudentModel?> getStudentByUserId(String userId) async {
    final client = _client;
    if (client != null) {
      try {
        final data = await client
            .from('students')
            .select()
            .or('id.eq.$userId,roll_number.eq.$userId')
            .maybeSingle();
        if (data != null) {
          return StudentModel.fromJson(Map<String, dynamic>.from(data));
        }
      } catch (e) {
        debugPrint('Error fetching student by userId from Supabase: $e');
      }
    }
    await Future.delayed(const Duration(milliseconds: 100));
    try {
      return _students.firstWhere((element) => element.id == userId || element.rollNumber == userId);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<StudentModel?> getStudentByEmail(String email) async {
    await Future.delayed(const Duration(milliseconds: 100));
    final normalized = email.toLowerCase();
    try {
      if (normalized.contains('ali')) {
        return _students.firstWhere((s) => s.rollNumber == 'FK-2026-001');
      } else if (normalized.contains('usman')) {
        return _students.firstWhere((s) => s.rollNumber == 'FK-2026-002');
      } else if (normalized.contains('ayesha')) {
        return _students.firstWhere((s) => s.rollNumber == 'FK-2026-003');
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> addStudent(StudentModel student) async {
    final client = _client;
    if (client != null) {
      try {
        await client.from('students').insert(student.toSupabaseJson());
        return;
      } catch (e) {
        debugPrint('Error inserting student into Supabase: $e');
      }
    }
    await Future.delayed(const Duration(milliseconds: 150));
    _students.add(student);
  }

  @override
  Future<StudentModel> updateStudent(StudentModel student) async {
    final isHifz = student.isHifzStudent ||
        student.gradeOrDepartment.trim().toLowerCase().contains('hifz') ||
        student.gradeOrDepartment.contains('حفظ');

    final updateData = <String, dynamic>{
      'roll_number': student.rollNumber,
      'full_name': student.fullName,
      'father_name': student.fatherName,
      'grade_or_department': student.gradeOrDepartment,
      'is_hifz_student': isHifz,
      'guardian_phone': student.guardianPhone,
      'is_active': student.isActive,
    };

    final client = _client;
    if (client != null) {
      final data = await client
          .from('students')
          .update(updateData)
          .eq('id', student.id)
          .select()
          .single();
      return StudentModel.fromJson(Map<String, dynamic>.from(data));
    }

    await Future.delayed(const Duration(milliseconds: 100));
    final updated = StudentModel(
      id: student.id,
      rollNumber: student.rollNumber,
      fullName: student.fullName,
      fatherName: student.fatherName,
      gradeOrDepartment: student.gradeOrDepartment,
      isHifzStudent: isHifz,
      guardianPhone: student.guardianPhone,
      admissionDate: student.admissionDate,
      isActive: student.isActive,
    );
    final index = _students.indexWhere(
      (s) => s.id == student.id || s.rollNumber == student.rollNumber,
    );
    if (index != -1) {
      _students[index] = updated;
    }
    return updated;
  }
}
