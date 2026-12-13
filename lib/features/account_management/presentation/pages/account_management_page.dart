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
import 'package:faiz_ul_kitab/features/account_management/domain/entities/parent_link.dart';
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

  /// Phase 3: children selected for a new parent account (many allowed).
  final Set<String> _selectedChildIds = {};
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  bool _isLoadingData = false;
  bool _loadStarted = false;
  String? _loadError;
  List<AccountProfile> _profiles = [];
  List<LinkableStudent> _students = [];
  List<LinkableTeacher> _teachers = [];

  /// Phase 3 parent_links rows; empty + [_parentLinksMissing] when the
  /// Phase 3 SQL has not been run yet (page still works for the rest).
  List<ParentLink> _parentLinks = [];
  bool _parentLinksMissing = false;
  String? _parentLinksError;

  /// Profile id whose link add/remove action is in flight.
  String? _linkBusyProfileId;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _linksToStudent => _role == UserRole.student;
  bool get _isParentRole => _role == UserRole.parent;
  bool get _linksToTeacher => _role == UserRole.teacher;

  List<ParentLink> _linksFor(String parentUserId) =>
      _parentLinks.where((l) => l.parentUserId == parentUserId).toList();

  /// Pre-Phase-3 link: a student record whose user_id is this parent
  /// and which has no parent_links row yet.
  List<LinkableStudent> _legacyChildrenFor(AccountProfile profile) {
    final linkedIds = _linksFor(profile.id).map((l) => l.studentId).toSet();
    return _students
        .where((st) => st.userId == profile.id && !linkedIds.contains(st.id))
        .toList();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoadingData = true;
      _loadError = null;
    });
    try {
      final profiles = await _repository.listProfiles();
      final students = await _repository.listLinkableStudents();
      final teachers = await _repository.listLinkableTeachers();
      // Parent links load separately: a missing Phase 3 table must not
      // break the rest of the page, it only disables multi-child links.
      var parentLinks = <ParentLink>[];
      var parentLinksMissing = false;
      String? parentLinksError;
      try {
        parentLinks = await _repository.listParentLinks();
      } on AccountManagementException catch (e) {
        if (e.isParentLinksTableMissing) {
          parentLinksMissing = true;
        } else {
          parentLinksError = e.message;
        }
      } catch (e) {
        parentLinksError = e.toString();
      }
      if (mounted) {
        setState(() {
          _profiles = profiles;
          _students = students;
          _teachers = teachers;
          _parentLinks = parentLinks;
          _parentLinksMissing = parentLinksMissing;
          _parentLinksError = parentLinksError;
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
        linkStudentIds: _isParentRole ? _selectedChildIds.toList() : const [],
      );
      if (!mounted) return;
      final childrenNote = result.linkedChildrenCount > 0
          ? ' Linked to ${result.linkedChildrenCount} '
              '${result.linkedChildrenCount == 1 ? 'child' : 'children'}.'
          : '';
      final message = result.confirmationPending
          ? 'Account created for ${_emailController.text.trim()}. Email '
              'confirmation is pending: the user must confirm their email '
              'before signing in.$childrenNote'
          : 'Account created for ${_emailController.text.trim()} '
              '(${_role.name}). Share the temporary password privately '
              '(in person or a private message — never in a group), and '
              'ask the user to change it from Settings after their first '
              'login.$childrenNote';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.green),
      );
      _nameController.clear();
      _emailController.clear();
      _passwordController.clear();
      setState(() {
        _linkRecordId = null;
        _selectedChildIds.clear();
      });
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
                          if (_parentLinksMissing ||
                              _parentLinksError != null) ...[
                            _buildParentLinksBanner(context),
                            const SizedBox(height: 16),
                          ],
                          _buildPasswordGuidance(context),
                          const SizedBox(height: 16),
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
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor: AppColors.primary
                                              .withOpacity(0.12),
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
                                            color: AppColors.accent
                                                .withOpacity(0.2),
                                            borderRadius:
                                                BorderRadius.circular(8),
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
                                      if (profile.role.toLowerCase() ==
                                          'parent')
                                        _buildParentChildrenSection(
                                            context, profile),
                                    ],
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

  /// Phase 5: honest guidance about temporary passwords. The app has
  /// no way for an admin to reset another user's password yet, so the
  /// temporary password must be handed over privately and changed by
  /// the user after first login (Settings > Change My Password).
  Widget _buildPasswordGuidance(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline_rounded,
              color: Colors.blue.shade700, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'عارضی پاس ورڈ صرف ذاتی طور پر بتائیں (گروپ میں ہرگز نہیں)۔ '
              'صارف پہلے لاگ ان کے بعد Settings سے اپنا پاس ورڈ خود '
              'بدل لے۔ ایڈمن ایپ کے اندر کسی دوسرے صارف کا پاس ورڈ '
              'ری سیٹ نہیں کر سکتا؛ اگر صارف پاس ورڈ بھول جائے تو وہ '
              'لاگ ان صفحے سے "Forgot password" استعمال کرے۔\n'
              'Share the temporary password privately (never in a group). '
              'The user should change it in Settings after first login. '
              'Admins cannot reset another user\'s password from the app '
              'yet — a user who forgets it should use "Forgot password" '
              'on the login page.',
              style: TextStyle(color: Colors.blue.shade900, fontSize: 12.5),
            ),
          ),
        ],
      ),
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
                    _selectedChildIds.clear();
                  });
                },
              ),
              if (_isParentRole) ...[
                const SizedBox(height: 14),
                _buildChildMultiSelect(context),
              ],
              if (_linksToStudent || _linksToTeacher) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<String?>(
                  value: _linkRecordId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _linksToTeacher
                        ? 'Link to Teacher Record'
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
                      : 'A student record holds one linked login: linking '
                          'here replaces any login already linked to that '
                          'record. Parent logins link to children '
                          'separately and do not affect this.',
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

  // ------------------------------------------------------------------
  // Phase 3: parent multi-child linking UI
  // ------------------------------------------------------------------

  Widget _buildParentLinksBanner(BuildContext context) {
    final message = _parentLinksMissing
        ? 'Parent multi-child linking needs one database step: run '
            'supabase/phase3_parent_links.sql in the Supabase SQL Editor. '
            'Until then, parent accounts can be created without children '
            'and existing single-child links keep working.'
        : 'Parent child links could not be loaded: $_parentLinksError';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded,
              color: Colors.amber.shade800, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                style: TextStyle(color: Colors.amber.shade900, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  /// Checkbox list of students for a new parent account. Siblings can
  /// all be ticked; the selection becomes parent_links rows.
  Widget _buildChildMultiSelect(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InputDecorator(
          decoration: InputDecoration(
            labelText: 'Link to Children (select all siblings)',
            prefixIcon: const Icon(Icons.family_restroom_rounded),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: _students.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('No active students found.',
                      style: TextStyle(color: Colors.grey)),
                )
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: ListView(
                    shrinkWrap: true,
                    children: _students.map((student) {
                      final selected = _selectedChildIds.contains(student.id);
                      return CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: selected,
                        title: Text(
                          '${student.fullName} (${student.rollNumber})',
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: student.isLinked
                            ? const Text(
                                'Has a linked login (student link is kept)')
                            : null,
                        onChanged: (checked) {
                          setState(() {
                            if (checked == true) {
                              _selectedChildIds.add(student.id);
                            } else {
                              _selectedChildIds.remove(student.id);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ),
        ),
        const SizedBox(height: 8),
        Text(
          _parentLinksMissing
              ? 'Multi-child linking is not set up yet (see the note '
                  'above). Creating this parent with children selected '
                  'will be refused until the Phase 3 SQL is run; create '
                  'without children, or run the SQL first.'
              : 'Tick every child of this parent. The parent portal will '
                  'show all of them with a child switcher. This does not '
                  'replace any child\'s own student login.',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
        ),
        if (_selectedChildIds.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${_selectedChildIds.length} '
              '${_selectedChildIds.length == 1 ? 'child' : 'children'} selected',
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary),
            ),
          ),
      ],
    );
  }

  /// Linked children under an existing parent account, with unlink and
  /// add-child actions. Legacy students.user_id links are shown too.
  Widget _buildParentChildrenSection(
      BuildContext context, AccountProfile profile) {
    final links = _linksFor(profile.id);
    final legacy = _legacyChildrenFor(profile);
    final busy = _linkBusyProfileId == profile.id;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Linked Children / منسلک بچے',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade700),
          ),
          const SizedBox(height: 6),
          if (links.isEmpty && legacy.isEmpty)
            Text(
              _parentLinksMissing
                  ? 'No child link visible. Run the Phase 3 SQL to link '
                      'children to this parent.'
                  : 'No children linked yet.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...links.map((link) => Chip(
                      avatar: const Icon(Icons.school_rounded, size: 16),
                      label: Text('${link.studentName} (${link.rollNumber})'),
                      deleteIcon: const Icon(Icons.link_off_rounded, size: 16),
                      onDeleted: busy
                          ? null
                          : () => _confirmUnlink(
                                profile: profile,
                                studentId: link.studentId,
                                studentName: link.studentName,
                                legacy: false,
                              ),
                    )),
                ...legacy.map((student) => Chip(
                      avatar: const Icon(Icons.history_rounded, size: 16),
                      label: Text(
                          '${student.fullName} (${student.rollNumber}) — old link'),
                      deleteIcon: const Icon(Icons.link_off_rounded, size: 16),
                      onDeleted: busy
                          ? null
                          : () => _confirmUnlink(
                                profile: profile,
                                studentId: student.id,
                                studentName: student.fullName,
                                legacy: true,
                              ),
                    )),
              ],
            ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: busy ? null : () => _showAddChildrenDialog(profile),
            icon: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.person_add_alt_1_rounded, size: 18),
            label: const Text('Add Child / بچہ شامل کریں'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmUnlink({
    required AccountProfile profile,
    required String studentId,
    required String studentName,
    required bool legacy,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Unlink child?'),
        content:
            Text('${profile.fullName} will no longer see $studentName in the '
                'parent portal. The student record itself is not changed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Unlink'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _linkBusyProfileId = profile.id);
    try {
      if (legacy) {
        await _repository.clearLegacyParentLink(
            parentUserId: profile.id, studentId: studentId);
      } else {
        await _repository.removeParentLink(
            parentUserId: profile.id, studentId: studentId);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$studentName unlinked from ${profile.fullName}.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _linkBusyProfileId = null);
    }
  }

  Future<void> _showAddChildrenDialog(AccountProfile profile) async {
    if (_parentLinksMissing) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(parentLinksMissingMessage),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final alreadyLinked = _linksFor(profile.id).map((l) => l.studentId).toSet();
    final candidates =
        _students.where((st) => !alreadyLinked.contains(st.id)).toList();
    final selected = <String>{};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Add children for ${profile.fullName}'),
          content: SizedBox(
            width: double.maxFinite,
            child: candidates.isEmpty
                ? const Text('All active students are already linked.')
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: ListView(
                      shrinkWrap: true,
                      children: candidates.map((student) {
                        return CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: selected.contains(student.id),
                          title: Text(
                            '${student.fullName} (${student.rollNumber})',
                            overflow: TextOverflow.ellipsis,
                          ),
                          onChanged: (checked) {
                            setDialogState(() {
                              if (checked == true) {
                                selected.add(student.id);
                              } else {
                                selected.remove(student.id);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              child: const Text('Link Selected'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || selected.isEmpty || !mounted) return;
    setState(() => _linkBusyProfileId = profile.id);
    try {
      final count = await _repository.addParentLinks(
          parentUserId: profile.id, studentIds: selected.toList());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$count ${count == 1 ? 'child' : 'children'} linked to '
              '${profile.fullName}.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _linkBusyProfileId = null);
    }
  }
}
