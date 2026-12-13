import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_text_field.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/features/account_management/data/datasources/account_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/account_management/data/repositories/account_repository_impl.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/entities/account_management.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/repositories/account_repository.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

/// Admin-only page to create teacher/parent/student (and accountant/
/// principal) logins and see existing profiles. Route access is also
/// restricted to admins in the router; the guard here is defence in depth
/// and keeps the page honest if reached some other way.
class AccountManagementPage extends StatefulWidget {
  final AccountRepository? repository;

  const AccountManagementPage({super.key, this.repository});

  @override
  State<AccountManagementPage> createState() => _AccountManagementPageState();
}

class _AccountManagementPageState extends State<AccountManagementPage> {
  late final AccountRepository _repository = widget.repository ??
      AccountRepositoryImpl(
        remoteDataSource: AccountRemoteDataSourceImpl(),
      );

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  // Admin accounts are deliberately not creatable here; a new admin is
  // made in the Supabase dashboard so this page cannot mint full access.
  static const List<UserRole> _creatableRoles = [
    UserRole.teacher,
    UserRole.parent,
    UserRole.student,
    UserRole.accountant,
    UserRole.principal,
  ];

  UserRole _role = UserRole.teacher;
  String? _linkRecordId;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  bool _isLoadingData = false;
  bool _loadStarted = false;
  String? _loadError;
  List<AccountProfile> _profiles = [];
  List<LinkableStudent> _students = [];
  List<LinkableTeacher> _teachers = [];

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _linksToStudent =>
      _role == UserRole.student || _role == UserRole.parent;
  bool get _linksToTeacher => _role == UserRole.teacher;

  Future<void> _loadData() async {
    setState(() {
      _isLoadingData = true;
      _loadError = null;
    });
    try {
      final profiles = await _repository.listProfiles();
      final students = await _repository.listLinkableStudents();
      final teachers = await _repository.listLinkableTeachers();
      if (mounted) {
        setState(() {
          _profiles = profiles;
          _students = students;
          _teachers = teachers;
          _isLoadingData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e.toString();
          _isLoadingData = false;
        });
      }
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSubmitting = true);
    try {
      final result = await _repository.createAccount(
        fullName: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
        role: _role,
        linkStudentId: _linksToStudent ? _linkRecordId : null,
        linkTeacherId: _linksToTeacher ? _linkRecordId : null,
      );
      if (!mounted) return;
      final message = result.confirmationPending
          ? 'Account created for ${_emailController.text.trim()}. Email '
              'confirmation is pending: the user must confirm their email '
              'before signing in.'
          : 'Account created for ${_emailController.text.trim()} '
              '(${_role.name}). Share the temporary password with the user.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.green),
      );
      _nameController.clear();
      _emailController.clear();
      _passwordController.clear();
      setState(() => _linkRecordId = null);
      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        final isAdmin = authState is AuthenticatedState &&
            authState.user.role == UserRole.admin;

        if (!isAdmin) {
          return Scaffold(
            appBar: AppBar(title: const Text('User Accounts / صارف اکاؤنٹس')),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_rounded, size: 56, color: AppColors.accent),
                    SizedBox(height: 16),
                    Text(
                      'Admin only',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Only an admin can create or view user accounts. '
                      'Please sign in with an admin account.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (!_loadStarted) {
          _loadStarted = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _loadData();
          });
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('User Accounts / صارف اکاؤنٹس'),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _isLoadingData ? null : _loadData,
              ),
            ],
          ),
          body: _isLoadingData && _profiles.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null && _profiles.isEmpty
                  ? AppErrorWidget(message: _loadError!, onRetry: _loadData)
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const PortalHeroHeader(
                            title: 'Create Login Accounts',
                            subtitle: 'Teacher, Parent & Student Portal Access',
                            roleBadge: 'ADMIN / اکاؤنٹ بنائیں',
                            icon: Icons.manage_accounts_rounded,
                          ),
                          const SizedBox(height: 20),
                          _buildCreateForm(context),
                          const SizedBox(height: 24),
                          Text(
                            'Existing Accounts / موجودہ اکاؤنٹس (${_profiles.length})',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 12),
                          if (_profiles.isEmpty)
                            const Text(
                              'No profiles found.',
                              style: TextStyle(color: Colors.grey),
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _profiles.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final profile = _profiles[index];
                                return Card(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor:
                                          AppColors.primary.withOpacity(0.12),
                                      child: const Icon(
                                        Icons.person_rounded,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    title: Text(
                                      profile.fullName.isEmpty
                                          ? '(no name)'
                                          : profile.fullName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    subtitle: Text(profile.email),
                                    trailing: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color:
                                            AppColors.accent.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        profile.role.toUpperCase(),
                                        style: const TextStyle(
                                          color: AppColors.primaryDark,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
        );
      },
    );
  }

  Widget _buildCreateForm(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1.5,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'New Account / نیا اکاؤنٹ',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _nameController,
                hintText: 'e.g. Qari Tariq Ali',
                labelText: 'Full Name',
                prefixIcon: const Icon(Icons.person_rounded),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Full name is required'
                    : null,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _emailController,
                hintText: 'e.g. teacher@example.com',
                labelText: 'Email',
                keyboardType: TextInputType.emailAddress,
                prefixIcon: const Icon(Icons.email_rounded),
                validator: (value) =>
                    (value == null || !value.trim().contains('@'))
                        ? 'Enter a valid email address'
                        : null,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _passwordController,
                hintText: 'At least 6 characters',
                labelText: 'Temporary Password',
                obscureText: _obscurePassword,
                prefixIcon: const Icon(Icons.lock_rounded),
                suffixIcon: IconButton(
                  icon: Icon(_obscurePassword
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
                validator: (value) => (value == null || value.length < 6)
                    ? 'Password must be at least 6 characters'
                    : null,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<UserRole>(
                value: _role,
                decoration: InputDecoration(
                  labelText: 'Role',
                  prefixIcon: const Icon(Icons.badge_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: _creatableRoles
                    .map(
                      (role) => DropdownMenuItem<UserRole>(
                        value: role,
                        child: Text(
                          role.name[0].toUpperCase() + role.name.substring(1),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _role = value;
                    _linkRecordId = null;
                  });
                },
              ),
              if (_linksToStudent || _linksToTeacher) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<String?>(
                  value: _linkRecordId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _linksToTeacher
                        ? 'Link to Teacher Record'
                        : _role == UserRole.parent
                            ? 'Link to Child (Student Record)'
                            : 'Link to Student Record',
                    prefixIcon: const Icon(Icons.link_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No link'),
                    ),
                    if (_linksToTeacher)
                      ..._teachers.map(
                        (teacher) => DropdownMenuItem<String?>(
                          value: teacher.id,
                          child: Text(
                            '${teacher.name} (${teacher.employeeId})'
                            '${teacher.isLinked ? ' — already linked' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    if (_linksToStudent)
                      ..._students.map(
                        (student) => DropdownMenuItem<String?>(
                          value: student.id,
                          child: Text(
                            '${student.fullName} (${student.rollNumber})'
                            '${student.isLinked ? ' — already linked' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _linkRecordId = value),
                ),
                const SizedBox(height: 8),
                Text(
                  _linksToTeacher
                      ? 'Linking connects this login to the teacher record '
                          'so the teacher portal shows their own classes.'
                      : 'A student record holds one linked login, shared '
                          'by student and parent roles: linking here '
                          'replaces any login already linked to that record.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  text: 'Create Account',
                  icon: Icons.person_add_rounded,
                  isLoading: _isSubmitting,
                  onPressed: _isSubmitting ? null : _submit,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
