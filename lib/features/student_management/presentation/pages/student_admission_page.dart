import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_text_field.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_local_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/repositories/student_repository_impl.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_bloc.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_event.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_state.dart';
import 'package:faiz_ul_kitab/features/structure_management/presentation/widgets/class_section_picker.dart';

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
  // Phase 6a optional profile fields.
  final _guardianRelationController = TextEditingController();
  final _phone2Controller = TextEditingController();
  final _addressController = TextEditingController();
  final _previousSchoolController = TextEditingController();
  final _bFormController = TextEditingController();
  bool _isHifz = false;
  DateTime? _dateOfBirth;
  String? _gender;

  /// Null until the picker reports: true = classes exist (dropdowns),
  /// false = Phase 6a SQL not run / no classes (free-text fallback).
  bool? _classesAvailable;
  ClassSectionSelection? _classSelection;

  @override
  void initState() {
    super.initState();
    _departmentController.addListener(_onDepartmentChanged);
  }

  void _onDepartmentChanged() {
    final dept = _departmentController.text.trim().toLowerCase();
    final isHifzText =
        dept.contains('hifz') || _departmentController.text.contains('حفظ');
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
    _guardianRelationController.dispose();
    _phone2Controller.dispose();
    _addressController.dispose();
    _previousSchoolController.dispose();
    _bFormController.dispose();
    super.dispose();
  }

  String? _optionalText(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      // With classes available, grade_or_department is synced to the
      // chosen class name; the free-text field is only the fallback
      // (Phase 6a SQL not run yet, or no class chosen).
      final className = _classSelection?.className?.trim() ?? '';
      final dept =
          className.isNotEmpty ? className : _departmentController.text.trim();
      if (dept.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please select a class or enter the department. / '
              'براہ کرم کلاس منتخب کریں یا شعبہ درج کریں۔',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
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
        classId: _classSelection?.classId,
        sectionId: _classSelection?.sectionId,
        dateOfBirth: _dateOfBirth,
        gender: _gender,
        address: _optionalText(_addressController),
        guardianRelation: _optionalText(_guardianRelationController),
        guardianPhone2: _optionalText(_phone2Controller),
        previousSchool: _optionalText(_previousSchoolController),
        bFormNumber: _optionalText(_bFormController),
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
                      requiredFieldValidator(val, label: 'Roll number'),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _fullNameController,
                  hintText: 'Student Full Name',
                  labelText: 'Full Name',
                  validator: (val) =>
                      requiredFieldValidator(val, label: 'Student name'),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _fatherNameController,
                  hintText: 'Father Name',
                  labelText: 'Father Name',
                  validator: (val) =>
                      requiredFieldValidator(val, label: 'Father name'),
                ),
                const SizedBox(height: 16),
                // Phase 6a: class/section dropdowns when structure is
                // set up; free-text department otherwise (unchanged
                // pre-Phase-6 behaviour).
                ClassSectionPicker(
                  showSetupNote: true,
                  onAvailabilityChanged: (available) {
                    if (mounted && _classesAvailable != available) {
                      setState(() => _classesAvailable = available);
                    }
                  },
                  onChanged: (selection) {
                    setState(() {
                      _classSelection = selection;
                      final className = selection?.className ?? '';
                      if (className.toLowerCase().contains('hifz') ||
                          className.contains('حفظ')) {
                        _isHifz = true;
                      }
                    });
                  },
                ),
                if (_classesAvailable == false) ...[
                  const SizedBox(height: 4),
                  AppTextField(
                    controller: _departmentController,
                    hintText: 'Grade / Department (e.g. Hifz Dept)',
                    labelText: 'Department',
                    validator: (val) =>
                        requiredFieldValidator(val, label: 'Department'),
                  ),
                ] else if (_classesAvailable == true &&
                    _classSelection?.classId == null) ...[
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _departmentController,
                    hintText: 'Or type department if no class (e.g. Hifz Dept)',
                    labelText: 'Department (optional if class selected)',
                  ),
                ],
                const SizedBox(height: 16),
                AppTextField(
                  controller: _phoneController,
                  hintText: 'Guardian Phone Number',
                  labelText: 'Phone Number',
                  keyboardType: TextInputType.phone,
                  validator: (val) => pakistaniPhoneValidator(val),
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  title: const Text('Enrolled in Hifz Department'),
                  subtitle: const Text(
                      'شعبہ حفظ میں داخلہ (Auto-syncs with Department)'),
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
                const SizedBox(height: 12),
                // Phase 6a optional profile details.
                Text(
                  'More Details (optional) / مزید تفصیلات',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        value: _gender,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Gender / جنس',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Not set / مقرر نہیں'),
                          ),
                          DropdownMenuItem<String?>(
                            value: 'Male',
                            child: Text('Male / لڑکا'),
                          ),
                          DropdownMenuItem<String?>(
                            value: 'Female',
                            child: Text('Female / لڑکی'),
                          ),
                        ],
                        onChanged: (value) => setState(() => _gender = value),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.cake_rounded),
                        label: Text(
                          _dateOfBirth == null
                              ? 'Date of Birth / تاریخ پیدائش'
                              : '${_dateOfBirth!.day}/${_dateOfBirth!.month}/${_dateOfBirth!.year}',
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _dateOfBirth ??
                                DateTime.now()
                                    .subtract(const Duration(days: 365 * 8)),
                            firstDate: DateTime(1990),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setState(() => _dateOfBirth = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _guardianRelationController,
                  hintText: 'e.g. Father, Mother, Uncle',
                  labelText: 'Guardian Relation / سرپرست کا رشتہ',
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _phone2Controller,
                  hintText: 'Second guardian phone (optional)',
                  labelText: 'Guardian Phone 2 / دوسرا نمبر',
                  keyboardType: TextInputType.phone,
                  validator: (val) =>
                      pakistaniPhoneValidator(val, required: false),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _addressController,
                  hintText: 'Home address',
                  labelText: 'Address / پتہ',
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _previousSchoolController,
                  hintText: 'Previous school / madrasa (optional)',
                  labelText: 'Previous School / سابقہ مدرسہ',
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _bFormController,
                  hintText: 'B-Form number (optional)',
                  labelText: 'B-Form Number / ب فارم نمبر',
                  keyboardType: TextInputType.number,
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
