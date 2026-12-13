import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_text_field.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_local_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/repositories/student_repository_impl.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_bloc.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_event.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_state.dart';

class StudentAdmissionPage extends StatelessWidget {
  const StudentAdmissionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => StudentBloc(
        repository: StudentRepositoryImpl(
          localDataSource: StudentLocalDataSourceImpl(),
          remoteDataSource: StudentRemoteDataSourceImpl(),
        ),
      ),
      child: const StudentAdmissionView(),
    );
  }
}

class StudentAdmissionView extends StatefulWidget {
  const StudentAdmissionView({super.key});

  @override
  State<StudentAdmissionView> createState() => _StudentAdmissionViewState();
}

class _StudentAdmissionViewState extends State<StudentAdmissionView> {
  final _formKey = GlobalKey<FormState>();
  final _rollNumberController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _fatherNameController = TextEditingController();
  final _departmentController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isHifz = false;

  @override
  void initState() {
    super.initState();
    _departmentController.addListener(_onDepartmentChanged);
  }

  void _onDepartmentChanged() {
    final dept = _departmentController.text.trim().toLowerCase();
    final isHifzText = dept.contains('hifz') || _departmentController.text.contains('حفظ');
    if (isHifzText && !_isHifz) {
      setState(() {
        _isHifz = true;
      });
    }
  }

  @override
  void dispose() {
    _departmentController.removeListener(_onDepartmentChanged);
    _rollNumberController.dispose();
    _fullNameController.dispose();
    _fatherNameController.dispose();
    _departmentController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final dept = _departmentController.text.trim();
      final isHifz = _isHifz ||
          dept.toLowerCase().contains('hifz') ||
          dept.contains('حفظ');

      final student = Student(
        id: 'st_${DateTime.now().millisecondsSinceEpoch}',
        rollNumber: _rollNumberController.text.trim(),
        fullName: _fullNameController.text.trim(),
        fatherName: _fatherNameController.text.trim(),
        gradeOrDepartment: dept,
        isHifzStudent: isHifz,
        guardianPhone: _phoneController.text.trim(),
        admissionDate: DateTime.now(),
      );

      context.read<StudentBloc>().add(SubmitStudentAdmission(student));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('New Student Admission'),
      ),
      body: BlocListener<StudentBloc, StudentState>(
        listener: (context, state) {
          if (state is StudentAdmissionSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Student ${state.newStudent.fullName} admitted successfully!',
                ),
                backgroundColor: Colors.green,
              ),
            );
            if (Navigator.of(context).canPop()) {
              context.pop();
            } else {
              context.goNamed(RouteNames.studentsList);
            }
          } else if (state is StudentError) {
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
                  'Student Admission Form',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 20),
                AppTextField(
                  controller: _rollNumberController,
                  hintText: 'Roll Number (e.g. FK-104)',
                  labelText: 'Roll Number',
                  validator: (val) =>
                      val == null || val.isEmpty ? 'Please enter roll number' : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _fullNameController,
                  hintText: 'Student Full Name',
                  labelText: 'Full Name',
                  validator: (val) =>
                      val == null || val.isEmpty ? 'Please enter student name' : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _fatherNameController,
                  hintText: 'Father Name',
                  labelText: 'Father Name',
                  validator: (val) =>
                      val == null || val.isEmpty ? 'Please enter father name' : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _departmentController,
                  hintText: 'Grade / Department (e.g. Hifz Dept)',
                  labelText: 'Department',
                  validator: (val) =>
                      val == null || val.isEmpty ? 'Please enter department' : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _phoneController,
                  hintText: 'Guardian Phone Number',
                  labelText: 'Phone Number',
                  keyboardType: TextInputType.phone,
                  validator: (val) =>
                      val == null || val.isEmpty ? 'Please enter phone number' : null,
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  title: const Text('Enrolled in Hifz Department'),
                  subtitle: const Text('شعبہ حفظ میں داخلہ (Auto-syncs with Department)'),
                  value: _isHifz,
                  onChanged: (val) {
                    setState(() {
                      _isHifz = val;
                      if (val && _departmentController.text.trim().isEmpty) {
                        _departmentController.text = 'Hifz';
                      }
                    });
                  },
                ),
                const SizedBox(height: 28),
                BlocBuilder<StudentBloc, StudentState>(
                  builder: (context, state) {
                    return SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        text: 'Submit Admission',
                        icon: Icons.check_circle_rounded,
                        isLoading: state is StudentLoading,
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
