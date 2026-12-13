import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/datasources/diary_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';

class TeacherDiaryEntryPage extends StatefulWidget {
  const TeacherDiaryEntryPage({super.key});

  @override
  State<TeacherDiaryEntryPage> createState() => _TeacherDiaryEntryPageState();
}

class _TeacherDiaryEntryPageState extends State<TeacherDiaryEntryPage> {
  final DiaryRemoteDataSource _diaryDataSource = DiaryRemoteDataSourceImpl();
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();
  final TeacherRemoteDataSource _teacherDataSource =
      TeacherRemoteDataSourceImpl();

  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController(text: 'Sabaq Daur (Quran)');
  final _classworkController = TextEditingController();
  final _homeworkController = TextEditingController();
  final _remarksController = TextEditingController();
  final _instructionsController = TextEditingController();

  List<StudentModel> _students = [];
  StudentModel? _selectedStudent;
  String _teacherName = 'Ustad';
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadAuthorizedData();
  }

  Future<void> _loadAuthorizedData() async {
    setState(() => _isLoading = true);
    try {
      final authState = context.read<AuthBloc>().state;
      String teacherEmail = '';
      if (authState is AuthenticatedState) {
        teacherEmail = authState.user.email;
      }

      final teacher = await _teacherDataSource.getTeacherByEmail(teacherEmail);
      if (teacher != null) {
        _teacherName = teacher.name;
      }

      final allStudents = await _studentDataSource.getStudents();

      if (teacher != null) {
        _students = allStudents.where((s) {
          if (teacher.department.contains('Hifz')) {
            return s.isHifzStudent || s.gradeOrDepartment.contains('Hifz');
          }
          return !s.isHifzStudent;
        }).toList();
      } else {
        _students = allStudents;
      }

      if (_students.isNotEmpty) {
        _selectedStudent = _students.first;
      }

      if (mounted) setState(() => _isLoading = false);
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitDiary() async {
    if (!_formKey.currentState!.validate() || _selectedStudent == null) return;
    setState(() => _isSubmitting = true);

    try {
      final entry = StudentDiaryModel(
        id: 'dir-${DateTime.now().millisecondsSinceEpoch}',
        studentId: _selectedStudent!.id,
        studentName: _selectedStudent!.fullName,
        rollNumber: _selectedStudent!.rollNumber,
        department: _selectedStudent!.gradeOrDepartment,
        subject: _subjectController.text.trim(),
        teacherName: _teacherName,
        date: DateTime.now(),
        classwork: _classworkController.text.trim(),
        homework: _homeworkController.text.trim(),
        teacherRemarks: _remarksController.text.trim().isEmpty
            ? null
            : _remarksController.text.trim(),
        instructions: _instructionsController.text.trim().isEmpty
            ? null
            : _instructionsController.text.trim(),
        isCompleted: false,
      );

      await _diaryDataSource.submitDiaryEntry(entry);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Diary updated for ${_selectedStudent!.fullName}'),
            backgroundColor: AppColors.primary,
          ),
        );
        _classworkController.clear();
        _homeworkController.clear();
        _remarksController.clear();
        _instructionsController.clear();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Diary Entry / روزنامچہ و ہوم ورک'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Card(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 1.5,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Select Student / طالب علم منتخب کریں',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<StudentModel>(
                              value: _selectedStudent,
                              items: _students.map((s) {
                                return DropdownMenuItem(
                                  value: s,
                                  child:
                                      Text('${s.fullName} (${s.rollNumber})'),
                                );
                              }).toList(),
                              onChanged: (val) =>
                                  setState(() => _selectedStudent = val),
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.person_rounded),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 1.5,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Task Details / روزنامچہ و اسباق کی تفصیل',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _subjectController,
                              decoration: const InputDecoration(
                                labelText: 'Subject / مضمون',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.menu_book_rounded),
                              ),
                              validator: (v) =>
                                  v == null || v.isEmpty ? 'Required' : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _classworkController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Classwork / کلاس کا کام',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.edit_note_rounded),
                              ),
                              validator: (v) =>
                                  v == null || v.isEmpty ? 'Required' : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _homeworkController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText:
                                    'Homework / گھر کا کام (سبق و یادداشت)',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.home_work_rounded),
                              ),
                              validator: (v) =>
                                  v == null || v.isEmpty ? 'Required' : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _remarksController,
                              decoration: const InputDecoration(
                                labelText: 'Teacher Remarks / استاد کی رائے',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.rate_review_rounded),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _isSubmitting ? null : _submitDiary,
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2))
                            : const Icon(Icons.check_circle_rounded),
                        label: Text(_isSubmitting
                            ? 'Saving...'
                            : 'Save Diary / روزنامچہ درج کریں'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
