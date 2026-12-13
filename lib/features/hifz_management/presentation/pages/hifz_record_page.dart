import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_text_field.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_local_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/repositories/hifz_repository_impl.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_bloc.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_event.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_state.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

class HifzRecordPage extends StatelessWidget {
  const HifzRecordPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => HifzBloc(
        repository: HifzRepositoryImpl(
          localDataSource: HifzLocalDataSourceImpl(),
          remoteDataSource: HifzRemoteDataSourceImpl(),
        ),
      ),
      child: const HifzRecordView(),
    );
  }
}

class HifzRecordView extends StatefulWidget {
  const HifzRecordView({super.key});

  @override
  State<HifzRecordView> createState() => _HifzRecordViewState();
}

class _HifzRecordViewState extends State<HifzRecordView> {
  final _formKey = GlobalKey<FormState>();

  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();
  List<StudentModel> _students = [];
  StudentModel? _selectedStudent;

  DateTime _selectedDate = DateTime.now();
  final _paraController = TextEditingController(text: '18');
  final _sabaqController =
      TextEditingController(text: 'Para 18, Page 12 (15 lines)');
  final _sabqiController = TextEditingController(text: 'Para 18, Page 1 to 11');
  final _manzilController = TextEditingController(text: 'Para 12 (Quarter 1)');
  final _remarksController =
      TextEditingController(text: 'Good performance and pronunciation.');
  HifzGrade _selectedGrade = HifzGrade.mumtaz;
  bool _isCompletedHafiz = false;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    final List<StudentModel> list;
    try {
      list = await _studentDataSource.getStudents();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to load students: $e'),
              backgroundColor: Colors.red),
        );
      }
      return;
    }
    if (mounted) {
      setState(() {
        _students = list;
        if (_students.isNotEmpty) {
          _selectedStudent = _students.first;
        }
      });
    }
  }

  @override
  void dispose() {
    _paraController.dispose();
    _sabaqController.dispose();
    _sabqiController.dispose();
    _manzilController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      if (_selectedStudent == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a student')),
        );
        return;
      }

      final para = int.tryParse(_paraController.text.trim()) ?? 1;
      final record = HifzRecord(
        id: 'hifz_${DateTime.now().millisecondsSinceEpoch}',
        studentId: _selectedStudent!.id,
        studentName: _selectedStudent!.fullName,
        rollNumber: _selectedStudent!.rollNumber,
        currentPara: para,
        sabaq: _sabaqController.text.trim(),
        sabqi: _sabqiController.text.trim(),
        manzil: _manzilController.text.trim(),
        grade: _selectedGrade,
        recordDate: _selectedDate,
        teacherRemarks: _remarksController.text.trim(),
        isCompletedHafiz: _isCompletedHafiz,
        completionDate: _isCompletedHafiz ? _selectedDate : null,
        totalParasCompleted: _isCompletedHafiz ? 30 : para,
      );

      context.read<HifzBloc>().add(SaveHifzRecordEvent(record));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Hifz Progress Entry'),
      ),
      body: BlocListener<HifzBloc, HifzState>(
        listener: (context, state) {
          if (state is HifzSaveSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.green,
                // The Phase 3 remarks notice is longer; keep it readable.
                duration: Duration(
                    seconds: state.message.contains('phase3') ? 10 : 4),
              ),
            );
            if (Navigator.of(context).canPop()) {
              context.pop();
            } else {
              context.goNamed(RouteNames.hifzProgress);
            }
          } else if (state is HifzError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Record Hifz Lesson & Revisions',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Track Daily Sabaq, Sabqi, Manzil, and Hafiz completion status',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 20),

                // 1. Student Selection Dropdown
                Text('Select Student', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                DropdownButtonFormField<StudentModel>(
                  value: _selectedStudent,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.school_rounded),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                  ),
                  items: _students.map((student) {
                    return DropdownMenuItem<StudentModel>(
                      value: student,
                      child:
                          Text('${student.fullName} (${student.rollNumber})'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedStudent = val;
                    });
                  },
                  validator: (val) =>
                      val == null ? 'Please select a student' : null,
                ),
                const SizedBox(height: 16),

                // 2. Entry Date Selection
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Date: ${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setState(() {
                            _selectedDate = picked;
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today_rounded),
                      label: const Text('Change Date'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 3. Current Para
                AppTextField(
                  controller: _paraController,
                  hintText: 'Current Para Number (1-30)',
                  labelText: 'Current Para (Juz)',
                  keyboardType: TextInputType.number,
                  validator: (val) {
                    if (val == null || val.isEmpty) return 'Enter Para number';
                    final p = int.tryParse(val);
                    if (p == null || p < 1 || p > 30)
                      return 'Enter valid Para (1-30)';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 4. Sabaq (Daily Lesson)
                AppTextField(
                  controller: _sabaqController,
                  hintText: 'Daily Sabaq (New Lesson)',
                  labelText: 'Sabaq (Daily Lesson)',
                  validator: (val) =>
                      val == null || val.isEmpty ? 'Enter Sabaq details' : null,
                ),
                const SizedBox(height: 16),

                // 5. Sabqi (Recent Revision)
                AppTextField(
                  controller: _sabqiController,
                  hintText: 'Sabqi (Recent Revision)',
                  labelText: 'Sabqi (Recent Revision)',
                  validator: (val) =>
                      val == null || val.isEmpty ? 'Enter Sabqi details' : null,
                ),
                const SizedBox(height: 16),

                // 6. Manzil (Old Revision)
                AppTextField(
                  controller: _manzilController,
                  hintText: 'Manzil (Old Revision)',
                  labelText: 'Manzil (Old Revision)',
                  validator: (val) => val == null || val.isEmpty
                      ? 'Enter Manzil details'
                      : null,
                ),
                const SizedBox(height: 16),

                // 7. Performance Grade
                Text('Recitation Performance Grade',
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                DropdownButtonFormField<HifzGrade>(
                  value: _selectedGrade,
                  decoration: InputDecoration(
                    prefixIcon:
                        const Icon(Icons.star_rounded, color: Colors.amber),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: HifzGrade.values.map((grade) {
                    final label = grade == HifzGrade.mumtaz
                        ? 'Mumtaz (Excellent / ممتاز)'
                        : grade == HifzGrade.jayyidJiddan
                            ? 'Jayyid Jiddan (Very Good / جيد جداً)'
                            : grade == HifzGrade.jayyid
                                ? 'Jayyid (Good / جيد)'
                                : 'Maqbool (Acceptable / مقبول)';
                    return DropdownMenuItem<HifzGrade>(
                      value: grade,
                      child: Text(label),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedGrade = val;
                      });
                    }
                  },
                ),
                const SizedBox(height: 16),

                // 8. Teacher Remarks
                AppTextField(
                  controller: _remarksController,
                  hintText: 'Teacher Remarks / Tajweed Comments',
                  labelText: 'Teacher Remarks',
                ),
                const SizedBox(height: 20),

                // 9. Hafiz Completion Toggle
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  child: SwitchListTile(
                    activeColor: Colors.amber.shade800,
                    title: const Text(
                        'Mark as Completed Hafiz-e-Quran (حافِظ القرآن)'),
                    subtitle: const Text(
                        'Check when student completes all 30 Paras (Certificate Ready)'),
                    value: _isCompletedHafiz,
                    onChanged: (val) {
                      setState(() {
                        _isCompletedHafiz = val;
                        if (val) {
                          _paraController.text = '30';
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(height: 28),

                // 10. Submit Button
                BlocBuilder<HifzBloc, HifzState>(
                  builder: (context, state) {
                    return SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        text: 'Save Hifz Record',
                        icon: Icons.auto_stories_rounded,
                        isLoading: state is HifzLoading,
                        onPressed: _submit,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
