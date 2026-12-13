import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_local_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/repositories/settings_repository_impl.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_bloc.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_event.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_state.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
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
  InstitutionSettings? _currentSettings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings & Institution Profile'),
      ),
      body: BlocConsumer<SettingsBloc, SettingsState>(
        listener: (context, state) {
          if (state is SettingsUpdateSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.green,
              ),
            );
          } else if (state is SettingsError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        builder: (context, state) {
          if (state is SettingsLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is SettingsError) {
            return AppErrorWidget(
              message: state.message,
              onRetry: () {
                context.read<SettingsBloc>().add(LoadSettingsEvent());
              },
            );
          }

          if (state is SettingsLoaded) {
            _currentSettings ??= state.settings;
            final s = _currentSettings!;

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

                  // 4-Tile Quick Setting Shortcuts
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
                        label: 'Campus Profile',
                        urduLabel: 'مدرسہ معلومات',
                        icon: Icons.account_balance_rounded,
                        color: AppColors.primary,
                        onTap: () {},
                      ),
                      ShortcutItem(
                        label: 'Academic Session',
                        urduLabel: 'تعلیمی سال',
                        icon: Icons.calendar_today_rounded,
                        color: AppColors.accent,
                        badgeText: s.academicYear,
                        onTap: () {},
                      ),
                      ShortcutItem(
                        label: 'Reports Center',
                        urduLabel: 'رپورٹس و ڈیٹا',
                        icon: Icons.analytics_rounded,
                        color: Colors.indigo.shade600,
                        onTap: () =>
                            context.pushNamed(RouteNames.reportsOverview),
                      ),
                      ShortcutItem(
                        label: 'Release Diagnostic',
                        urduLabel: 'سسٹم تشخیص',
                        icon: Icons.verified_user_rounded,
                        color: Colors.teal.shade700,
                        onTap: () =>
                            context.pushNamed(RouteNames.releaseStatus),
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
                    'Institution Branding & Info',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  SettingsTileWidget(
                    icon: Icons.account_balance_rounded,
                    title: 'Institution Name',
                    subtitle: s.institutionName,
                  ),
                  SettingsTileWidget(
                    icon: Icons.location_on_rounded,
                    title: 'Campus Address',
                    subtitle: s.address,
                  ),
                  SettingsTileWidget(
                    icon: Icons.phone_rounded,
                    title: 'Contact Phone',
                    subtitle: s.contactPhone,
                  ),
                  SettingsTileWidget(
                    icon: Icons.calendar_today_rounded,
                    title: 'Academic Session',
                    subtitle: s.academicYear,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'System Preferences',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  SettingsTileWidget(
                    icon: Icons.dark_mode_rounded,
                    title: 'Dark Theme Mode',
                    subtitle: s.isDarkMode ? 'Enabled' : 'Disabled',
                    trailing: Switch(
                      value: s.isDarkMode,
                      onChanged: (val) {
                        setState(() {
                          _currentSettings = s.copyWith(isDarkMode: val);
                        });
                      },
                    ),
                  ),
                  SettingsTileWidget(
                    icon: Icons.cloud_upload_rounded,
                    title: 'Auto Cloud Backup',
                    subtitle:
                        s.autoBackupEnabled ? 'Active (Daily)' : 'Disabled',
                    trailing: Switch(
                      value: s.autoBackupEnabled,
                      onChanged: (val) {
                        setState(() {
                          _currentSettings = s.copyWith(autoBackupEnabled: val);
                        });
                      },
                    ),
                  ),
                  SettingsTileWidget(
                    icon: Icons.language_rounded,
                    title: 'Interface Language',
                    subtitle: s.language,
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      text: 'Save Preferences',
                      icon: Icons.save_rounded,
                      onPressed: () {
                        context
                            .read<SettingsBloc>()
                            .add(UpdateSettingsEvent(_currentSettings!));
                      },
                    ),
                  ),
                ],
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }
}
