import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/datasources/results_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';

class ResultEntryPage extends StatefulWidget {
  const ResultEntryPage({super.key});

  @override
  State<ResultEntryPage> createState() => _ResultEntryPageState();
}

class _ResultEntryPageState extends State<ResultEntryPage> {
  final ResultsRemoteDataSource _resultsDataSource =
      ResultsRemoteDataSourceImpl();
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();
  final TeacherRemoteDataSource _teacherDataSource =
      TeacherRemoteDataSourceImpl();

  final _formKey = GlobalKey<FormState>();
  final _examTitleController =
      TextEditingController(text: 'Mid-Term Examination 2026');
  final _subjectController = TextEditingController(text: 'Tajweed & Qiraat');
  final _totalMarksController = TextEditingController(text: '100');
  final _obtainedMarksController = TextEditingController();
  final _remarksController = TextEditingController();

  List<StudentModel> _students = [];
  StudentModel? _selectedStudent;
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadAuthorizedStudents();
  }

  Future<void> _loadAuthorizedStudents() async {
    setState(() => _isLoading = true);
    try {
      final authState = context.read<AuthBloc>().state;
      String teacherEmail = '';
      if (authState is AuthenticatedState) {
        teacherEmail = authState.user.email;
      }

      final teacher = await _teacherDataSource.getTeacherByEmail(teacherEmail);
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

  Future<void> _submitResult() async {
    if (!_formKey.currentState!.validate() || _selectedStudent == null) return;

    setState(() => _isSubmitting = true);

    try {
      final total = double.tryParse(_totalMarksController.text) ?? 100;
      final obtained = double.tryParse(_obtainedMarksController.text) ?? 0;
      final percent = total > 0 ? (obtained / total) * 100 : 0.0;

      final newResult = ExamResultModel(
        id: 'res-${DateTime.now().millisecondsSinceEpoch}',
        studentId: _selectedStudent!.id,
        studentName: _selectedStudent!.fullName,
        rollNumber: _selectedStudent!.rollNumber,
        examTitle: _examTitleController.text.trim(),
        department: _selectedStudent!.gradeOrDepartment,
        subject: _subjectController.text.trim(),
        totalMarks: total,
        obtainedMarks: obtained,
        percentage: percent,
        grade: percent >= 90
            ? 'A+'
            : (percent >= 80 ? 'A' : (percent >= 70 ? 'B' : 'C')),
        teacherRemarks: _remarksController.text.trim(),
        examDate: DateTime.now(),
      );

      await _resultsDataSource.submitExamResult(newResult);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Result submitted for ${_selectedStudent!.fullName} (Grade: ${newResult.grade})'),
            backgroundColor: AppColors.primary,
          ),
        );
        _obtainedMarksController.clear();
        _remarksController.clear();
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
        title: const Text('Result Entry / نتائج کا اندراج'),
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
                              'Exam Details / امتحانی تفصیلات',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _examTitleController,
                              decoration: const InputDecoration(
                                labelText: 'Exam Title / امتحان کا نام',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.event_note_rounded),
                              ),
                              validator: (v) =>
                                  v == null || v.isEmpty ? 'Required' : null,
                            ),
                            const SizedBox(height: 12),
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
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _totalMarksController,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Total Marks',
                                      border: OutlineInputBorder(),
                                    ),
                                    validator: (v) => v == null || v.isEmpty
                                        ? 'Required'
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _obtainedMarksController,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Obtained Marks',
                                      border: OutlineInputBorder(),
                                    ),
                                    validator: (v) => v == null || v.isEmpty
                                        ? 'Required'
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _remarksController,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Teacher Remarks / استاد کے ریمارکس',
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
                        onPressed: _isSubmitting ? null : _submitResult,
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2))
                            : const Icon(Icons.check_circle_rounded),
                        label: Text(_isSubmitting
                            ? 'Submitting...'
                            : 'Save Result / نتیجہ محفوظ کریں'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
