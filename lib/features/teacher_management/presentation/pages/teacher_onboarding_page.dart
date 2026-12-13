import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_text_field.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_local_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/repositories/teacher_repository_impl.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_bloc.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_event.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_state.dart';

class TeacherOnboardingPage extends StatelessWidget {
  const TeacherOnboardingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => TeacherBloc(
        repository: TeacherRepositoryImpl(
          localDataSource: TeacherLocalDataSourceImpl(),
          remoteDataSource: TeacherRemoteDataSourceImpl(),
          networkInfo: NetworkInfoImpl(),
        ),
      ),
      child: const TeacherOnboardingView(),
    );
  }
}

class TeacherOnboardingView extends StatefulWidget {
  const TeacherOnboardingView({super.key});

  @override
  State<TeacherOnboardingView> createState() => _TeacherOnboardingViewState();
}

class _TeacherOnboardingViewState extends State<TeacherOnboardingView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _employeeIdController = TextEditingController();
  final _designationController = TextEditingController();
  final _departmentController = TextEditingController();
  final _phoneController = TextEditingController();
  final _qualificationController = TextEditingController();
  // Phase 6a optional profile fields.
  final _cnicController = TextEditingController();
  final _salaryController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _bankAccountController = TextEditingController();
  final _addressController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _employeeIdController.dispose();
    _designationController.dispose();
    _departmentController.dispose();
    _phoneController.dispose();
    _qualificationController.dispose();
    _cnicController.dispose();
    _salaryController.dispose();
    _bankNameController.dispose();
    _bankAccountController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  String? _optionalText(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final teacher = Teacher(
        id: 't_${DateTime.now().millisecondsSinceEpoch}',
        name: _nameController.text.trim(),
        employeeId: _employeeIdController.text.trim(),
        designation: _designationController.text.trim(),
        department: _departmentController.text.trim(),
        phone: _phoneController.text.trim(),
        qualification: _qualificationController.text.trim(),
        joiningDate: DateTime.now(),
        status: 'Active',
        cnic: _optionalText(_cnicController),
        salaryBasic:
            double.tryParse(_salaryController.text.trim().replaceAll(',', '')),
        bankName: _optionalText(_bankNameController),
        bankAccount: _optionalText(_bankAccountController),
        address: _optionalText(_addressController),
      );

      context.read<TeacherBloc>().add(AddTeacherEvent(teacher));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Faculty Onboarding'),
      ),
      body: BlocListener<TeacherBloc, TeacherState>(
        listener: (context, state) {
          if (state is TeacherOnboardingSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.green,
              ),
            );
            if (Navigator.of(context).canPop()) {
              context.pop(true);
            } else {
              context.goNamed(RouteNames.teachersList);
            }
          } else if (state is TeacherError) {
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
                  'New Teacher Registration',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 20),
                AppTextField(
                  controller: _nameController,
                  hintText: 'Full Name (e.g. Maulana Bilal)',
                  labelText: 'Teacher Name',
                  validator: (val) =>
                      requiredFieldValidator(val, label: 'Full name'),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _employeeIdController,
                  hintText: 'Employee ID (e.g. EMP-004)',
                  labelText: 'Employee ID',
                  validator: (val) =>
                      requiredFieldValidator(val, label: 'Employee ID'),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _designationController,
                  hintText: 'Designation (e.g. Senior Lecturer)',
                  labelText: 'Designation',
                  validator: (val) =>
                      requiredFieldValidator(val, label: 'Designation'),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _departmentController,
                  hintText: 'Department (e.g. Hifz Department)',
                  labelText: 'Department',
                  validator: (val) =>
                      requiredFieldValidator(val, label: 'Department'),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _phoneController,
                  hintText: 'Phone Number',
                  labelText: 'Contact Phone',
                  keyboardType: TextInputType.phone,
                  validator: (val) => pakistaniPhoneValidator(val),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _qualificationController,
                  hintText: 'Academic Qualification',
                  labelText: 'Qualification',
                  validator: (val) =>
                      requiredFieldValidator(val, label: 'Qualification'),
                ),
                const SizedBox(height: 20),
                Text(
                  'More Details (optional) / مزید تفصیلات',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _cnicController,
                  hintText: 'CNIC (e.g. 35202-1234567-1)',
                  labelText: 'CNIC / شناختی کارڈ نمبر',
                  keyboardType: TextInputType.number,
                  validator: (val) => cnicValidator(val),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _salaryController,
                  hintText: 'Basic monthly salary (PKR)',
                  labelText: 'Basic Salary / بنیادی تنخواہ',
                  keyboardType: TextInputType.number,
                  validator: (val) =>
                      optionalAmountValidator(val, label: 'salary'),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _bankNameController,
                  hintText: 'Bank name (optional)',
                  labelText: 'Bank Name / بینک کا نام',
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _bankAccountController,
                  hintText: 'Bank account / IBAN (optional)',
                  labelText: 'Bank Account / بینک اکاؤنٹ',
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _addressController,
                  hintText: 'Home address (optional)',
                  labelText: 'Address / پتہ',
                ),
                const SizedBox(height: 28),
                BlocBuilder<TeacherBloc, TeacherState>(
                  builder: (context, state) {
                    return SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        text: 'Register Teacher',
                        icon: Icons.person_add_alt_1_rounded,
                        isLoading: state is TeacherLoading,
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
