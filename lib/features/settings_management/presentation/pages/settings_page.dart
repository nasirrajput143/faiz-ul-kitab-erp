import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_text_field.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_bloc.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_event.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_state.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_local_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/repositories/settings_repository_impl.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_bloc.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_event.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_state.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/widgets/settings_tile_widget.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SettingsBloc(
        repository: SettingsRepositoryImpl(
          localDataSource: SettingsLocalDataSourceImpl(),
          remoteDataSource: SettingsRemoteDataSourceImpl(),
        ),
      )..add(LoadSettingsEvent()),
      child: const SettingsView(),
    );
  }
}

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _academicYearController = TextEditingController();

  /// Last settings received from the bloc; the form fields are synced
  /// from it once per distinct value so rebuilds never clobber typing.
  InstitutionSettings? _currentSettings;
  InstitutionSettings? _syncedSettings;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _academicYearController.dispose();
    super.dispose();
  }

  void _syncControllers(InstitutionSettings s) {
    if (_syncedSettings == s) return;
    _syncedSettings = s;
    _nameController.text = s.institutionName;
    _addressController.text = s.address;
    _phoneController.text = s.contactPhone;
    _emailController.text = s.email;
    _academicYearController.text = s.academicYear;
  }

  void _save() {
    final base = _currentSettings;
    if (base == null || _isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final updated = base.copyWith(
      institutionName: _nameController.text.trim(),
      address: _addressController.text.trim(),
      contactPhone: _phoneController.text.trim(),
      email: _emailController.text.trim(),
      academicYear: _academicYearController.text.trim(),
    );
    setState(() {
      _currentSettings = updated;
      _isSaving = true;
    });
    context.read<SettingsBloc>().add(UpdateSettingsEvent(updated));
  }

  Future<void> _showChangePasswordDialog() async {
    final repository = context.read<AuthBloc>().repository;
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _ChangePasswordDialog(
        onSubmit: (current, next) => repository.changePassword(
          currentPassword: current,
          newPassword: next,
        ),
      ),
    );
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'پاس ورڈ تبدیل ہو گیا۔ اگلی بار نئے پاس ورڈ سے لاگ ان کریں۔ '
            'Password changed. Use the new password next time you sign in.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings & Institution Profile'),
      ),
      body: BlocConsumer<SettingsBloc, SettingsState>(
        listener: (context, state) {
          if (state is SettingsUpdateSuccess) {
            setState(() => _isSaving = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.green,
              ),
            );
          } else if (state is SettingsError) {
            setState(() => _isSaving = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        builder: (context, state) {
          if (state is SettingsLoaded) {
            _currentSettings = state.settings;
            _syncControllers(state.settings);
          }

          final s = _currentSettings;
          if (s == null) {
            if (state is SettingsError) {
              return AppErrorWidget(
                message: state.message,
                onRetry: () {
                  context.read<SettingsBloc>().add(LoadSettingsEvent());
                },
              );
            }
            return const Center(child: CircularProgressIndicator());
          }

          // Once settings have loaded, keep the form on screen during
          // saving and after a save error (typed values are preserved).
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PortalHeroHeader(
                  title: 'System Preferences & Campus Profile',
                  subtitle: 'Madrasa Information, Configurations & Security',
                  roleBadge: 'SETTINGS / ترتیبات',
                  icon: Icons.settings_applications_rounded,
                ),
                const SizedBox(height: 20),

                // Quick shortcuts (only tiles that really navigate;
                // Phase 5 removed the dead Campus Profile / Academic
                // Session tiles — the editable form below covers both).
                Text(
                  'Administrative Sections / انتظامی شعبہ جات',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                PortalShortcutGrid(
                  items: [
                    ShortcutItem(
                      label: 'Reports Center',
                      urduLabel: 'رپورٹس و ڈیٹا',
                      icon: Icons.analytics_rounded,
                      color: Colors.indigo.shade600,
                      onTap: () =>
                          context.pushNamed(RouteNames.reportsOverview),
                    ),
                    ShortcutItem(
                      label: 'Classes & Subjects',
                      urduLabel: 'کلاسز و مضامین',
                      icon: Icons.class_rounded,
                      color: Colors.teal.shade700,
                      onTap: () =>
                          context.pushNamed(RouteNames.structureManagement),
                    ),
                    ShortcutItem(
                      label: 'Exams & Grading',
                      urduLabel: 'امتحانات و گریڈنگ',
                      icon: Icons.grading_rounded,
                      color: Colors.green.shade700,
                      onTap: () => context.pushNamed(RouteNames.exams),
                    ),
                    ShortcutItem(
                      label: 'User Accounts',
                      urduLabel: 'صارف اکاؤنٹس',
                      icon: Icons.manage_accounts_rounded,
                      color: Colors.deepPurple.shade600,
                      onTap: () => context.pushNamed(RouteNames.userAccounts),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                Text(
                  'Institution Info / مدرسہ معلومات',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'یہ معلومات محفوظ کرنے پر رپورٹس اور رسیدوں میں استعمال ہوں گی۔',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      AppTextField(
                        controller: _nameController,
                        labelText: 'Institution Name / ادارے کا نام',
                        hintText: 'e.g. Faiz-ul-Kitab Madrasa',
                        prefixIcon: const Icon(Icons.account_balance_rounded),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                                ? 'ادارے کا نام لازمی ہے۔ '
                                    'Institution name is required.'
                                : null,
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        controller: _addressController,
                        labelText: 'Campus Address / پتہ',
                        hintText: 'Street, area, city',
                        prefixIcon: const Icon(Icons.location_on_rounded),
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        controller: _phoneController,
                        labelText: 'Contact Phone / فون نمبر',
                        hintText: 'e.g. 0300-1234567',
                        keyboardType: TextInputType.phone,
                        prefixIcon: const Icon(Icons.phone_rounded),
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.isEmpty) return null;
                          if (!RegExp(r'^[+0-9][0-9\s\-()]{6,}$').hasMatch(v)) {
                            return 'درست فون نمبر لکھیں۔ '
                                'Enter a valid phone number.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        controller: _emailController,
                        labelText: 'Email / ای میل',
                        hintText: 'e.g. info@example.com',
                        keyboardType: TextInputType.emailAddress,
                        prefixIcon: const Icon(Icons.email_rounded),
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.isEmpty) return null;
                          if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(v)) {
                            return 'درست ای میل لکھیں۔ Enter a valid email.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        controller: _academicYearController,
                        labelText: 'Academic Year / تعلیمی سال',
                        hintText: 'e.g. 1447-1448 AH',
                        prefixIcon: const Icon(Icons.calendar_today_rounded),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                                ? 'تعلیمی سال لازمی ہے۔ '
                                    'Academic year is required.'
                                : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                Text(
                  'System Preferences / ترتیبات',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                // Phase 5: wired to the real theme mechanism (AppBloc,
                // the same one the drawer/dashboard toggles use). The
                // fake "Auto Cloud Backup" and non-functional language
                // tiles were removed.
                BlocBuilder<AppBloc, AppState>(
                  builder: (context, appState) {
                    final isDark = appState.themeMode == ThemeMode.dark;
                    return SettingsTileWidget(
                      icon: Icons.dark_mode_rounded,
                      title: 'Dark Theme / ڈارک تھیم',
                      subtitle:
                          isDark ? 'Enabled / فعال' : 'Disabled / غیر فعال',
                      trailing: Switch(
                        value: isDark,
                        onChanged: (val) {
                          context.read<AppBloc>().add(
                                AppThemeModeChanged(
                                  val ? ThemeMode.dark : ThemeMode.light,
                                ),
                              );
                          // Keep the stored column in step; it is
                          // written when Save is pressed.
                          setState(() {
                            _currentSettings = s.copyWith(isDarkMode: val);
                          });
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),

                Text(
                  'Security / سیکیورٹی',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                SettingsTileWidget(
                  icon: Icons.lock_reset_rounded,
                  title: 'Change My Password / اپنا پاس ورڈ بدلیں',
                  subtitle:
                      'موجودہ پاس ورڈ کی تصدیق کے بعد نیا پاس ورڈ مقرر کریں',
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showChangePasswordDialog,
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    text: 'Save Preferences / محفوظ کریں',
                    icon: Icons.save_rounded,
                    isLoading: _isSaving,
                    onPressed: _isSaving ? null : _save,
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Phase 5: change-my-password dialog. Re-authentication with the
/// current password happens in the auth datasource before the update.
class _ChangePasswordDialog extends StatefulWidget {
  final Future<void> Function(String currentPassword, String newPassword)
      onSubmit;

  const _ChangePasswordDialog({required this.onSubmit});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_currentController.text, _newController.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change Password / پاس ورڈ بدلیں'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_error != null) ...[
                Text(
                  _error!,
                  style: TextStyle(color: Colors.red.shade700, fontSize: 13),
                ),
                const SizedBox(height: 12),
              ],
              AppTextField(
                controller: _currentController,
                labelText: 'Current Password / موجودہ پاس ورڈ',
                hintText: '••••••••',
                obscureText: true,
                prefixIcon: const Icon(Icons.lock_rounded),
                validator: (value) => (value == null || value.isEmpty)
                    ? 'موجودہ پاس ورڈ لکھیں۔ Enter your current password.'
                    : null,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _newController,
                labelText: 'New Password / نیا پاس ورڈ',
                hintText: 'At least 6 characters / کم از کم 6 حروف',
                obscureText: true,
                prefixIcon: const Icon(Icons.lock_reset_rounded),
                validator: (value) {
                  if (value == null || value.length < 6) {
                    return 'نیا پاس ورڈ کم از کم 6 حروف کا ہو۔ '
                        'New password must be at least 6 characters.';
                  }
                  if (value == _currentController.text) {
                    return 'نیا پاس ورڈ موجودہ پاس ورڈ سے مختلف ہو۔ '
                        'New password must differ from the current one.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _confirmController,
                labelText: 'Confirm New Password / نیا پاس ورڈ دوبارہ لکھیں',
                hintText: '••••••••',
                obscureText: true,
                prefixIcon: const Icon(Icons.lock_rounded),
                validator: (value) => value != _newController.text
                    ? 'دونوں نئے پاس ورڈ ایک جیسے نہیں ہیں۔ '
                        'New passwords do not match.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              _isSubmitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel / منسوخ'),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text('Change / تبدیل کریں'),
        ),
      ],
    );
  }
}
