import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/config/app_config.dart';
import 'package:faiz_ul_kitab/core/export/id_cert_actions.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_bloc.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_event.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_state.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_event.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('sign_out')),
        content: Text(context.tr('logout_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.tr('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context); // Close drawer
              context.read<AuthBloc>().add(SignOutEvent());
            },
            child: Text(context.tr('sign_out'),
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppConfig.appName,
                      style:
                          Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                              ),
                    ),
                    BlocBuilder<AppBloc, AppState>(
                      builder: (context, appState) {
                        final isDark = appState.themeMode == ThemeMode.dark;
                        return IconButton(
                          icon: Icon(
                            isDark
                                ? Icons.light_mode_rounded
                                : Icons.dark_mode_rounded,
                            color: Colors.white,
                          ),
                          tooltip: isDark
                              ? context.tr('switch_to_light')
                              : context.tr('switch_to_dark'),
                          onPressed: () {
                            final nextMode =
                                isDark ? ThemeMode.light : ThemeMode.dark;
                            context
                                .read<AppBloc>()
                                .add(AppThemeModeChanged(nextMode));
                          },
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'v${AppConfig.appVersion}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                      ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.home),
            title: Text(context.tr('home')),
            onTap: () {
              Navigator.pop(context);
              context.goNamed(RouteNames.dashboard);
            },
          ),
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, authState) {
              final role = authState is AuthenticatedState
                  ? authState.user.role
                  : UserRole.admin;

              if (role == UserRole.teacher) {
                return Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.badge_rounded),
                      title: Text(context.tr('teacher_portal')),
                      onTap: () {
                        Navigator.pop(context);
                        context.goNamed(RouteNames.teacherPortal);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.school_rounded),
                      title: Text(context.tr('my_students')),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.teacherRoster);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.how_to_reg_rounded),
                      title: Text(context.tr('daily_attendance')),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.markAttendance);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.class_rounded),
                      title: Text(context.tr('classes_subjects')),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.structureManagement);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.auto_stories_rounded),
                      title: Text(context.tr('hifz_progress')),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.hifzProgress);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.assignment_rounded),
                      title: Text(context.tr('exams')),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.exams);
                      },
                    ),
                  ],
                );
              }

              if (role == UserRole.student) {
                return Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.school_rounded),
                      title: Text(context.tr('student_portal')),
                      onTap: () {
                        Navigator.pop(context);
                        context.goNamed(RouteNames.studentPortal);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.auto_stories_rounded),
                      title: Text(context.tr('hifz_tracker')),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.hifzProgress);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.fact_check_rounded),
                      title: Text(context.tr('my_attendance_history')),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.attendanceSummary);
                      },
                    ),
                  ],
                );
              }

              if (role == UserRole.parent) {
                return Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.family_restroom_rounded),
                      title: Text(context.tr('parent_portal')),
                      onTap: () {
                        Navigator.pop(context);
                        context.goNamed(RouteNames.parentPortal);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.auto_stories_rounded),
                      title: Text(context.tr('children_hifz')),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.hifzProgress);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.fact_check_rounded),
                      title: Text(context.tr('attendance_history')),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.attendanceSummary);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.receipt_long_rounded),
                      title: Text(context.tr('fee_vouchers')),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.feeVouchers);
                      },
                    ),
                  ],
                );
              }

              // Default Executive / Admin Navigation Suite
              return Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.dashboard_rounded),
                    title: Text(context.tr('dashboard')),
                    onTap: () {
                      Navigator.pop(context);
                      context.goNamed(RouteNames.dashboard);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.school_rounded),
                    title: Text(context.tr('students_directory')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.studentsList);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.badge_rounded),
                    title: Text(context.tr('teachers_staff')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.teachersList);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.account_balance_wallet_rounded),
                    title: Text(context.tr('finance_accounts')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.financeOverview);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.how_to_reg_rounded),
                    title: Text(context.tr('attendance_management')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.markAttendance);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.auto_stories_rounded),
                    title: Text(context.tr('hifz_tracker')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.hifzProgress);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.receipt_long_rounded),
                    title: Text(context.tr('fee_vouchers')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.feeVouchers);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.account_tree_rounded),
                    title: Text(context.tr('fee_structures')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.feeStructures);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.pending_actions_rounded),
                    title: Text(context.tr('dues_defaulters')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.duesAgeing);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.volunteer_activism_rounded),
                    title: Text(context.tr('donations')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.donations);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.payments_rounded),
                    title: Text(context.tr('payroll')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.payroll);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.class_rounded),
                    title: Text(context.tr('classes_subjects')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.structureManagement);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.grade_rounded),
                    title: Text(context.tr('exam_results')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.academicResults);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.assignment_rounded),
                    title: Text(context.tr('exams')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.exams);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.schedule_rounded),
                    title: Text(context.tr('timetable')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.timetableSchedule);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.campaign_rounded),
                    title: Text(context.tr('notices_circulars')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.notices);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.workspace_premium_rounded),
                    title: Text(context.tr('certificates')),
                    onTap: () {
                      final rootContext =
                          Navigator.of(context, rootNavigator: true).context;
                      Navigator.pop(context);
                      showCertificateDialog(rootContext);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.analytics_rounded),
                    title: Text(context.tr('reports_analytics')),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.reportsOverview);
                    },
                  ),
                ],
              );
            },
          ),
          // Phase 7: calendar/leave for everyone (leave excludes
          // accountant), data tools + audit for admin/principal.
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, authState) {
              final role = authState is AuthenticatedState
                  ? authState.user.role
                  : UserRole.admin;
              Widget tile(IconData icon, String key, String route) {
                return ListTile(
                  leading: Icon(icon),
                  title: Text(context.tr(key)),
                  onTap: () {
                    Navigator.pop(context);
                    context.pushNamed(route);
                  },
                );
              }

              return Column(
                children: [
                  tile(Icons.calendar_month_rounded, 'calendar',
                      RouteNames.calendar),
                  // Phase 8: library for every role (manage actions
                  // gated in page + RLS); admissions + Reminder
                  // Center admin/principal only.
                  tile(Icons.local_library_rounded, 'library',
                      RouteNames.library),
                  if (role == UserRole.admin ||
                      role == UserRole.principal) ...[
                    tile(Icons.how_to_reg_rounded, 'admissions',
                        RouteNames.admissions),
                    tile(Icons.notifications_active_rounded,
                        'reminder_center', RouteNames.reminders),
                  ],
                  if (role != UserRole.accountant)
                    tile(Icons.event_note_rounded, 'leave_applications',
                        RouteNames.leaveApplications),
                  if (role == UserRole.admin ||
                      role == UserRole.principal) ...[
                    tile(Icons.upload_file_rounded, 'import',
                        RouteNames.dataImport),
                    tile(Icons.fact_check_rounded, 'audit_log',
                        RouteNames.auditLog),
                  ],
                  if (role == UserRole.admin)
                    tile(Icons.backup_rounded, 'backup',
                        RouteNames.backupExport),
                ],
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings_rounded),
            title: Text(context.tr('settings_profile')),
            onTap: () {
              Navigator.pop(context);
              context.pushNamed(RouteNames.settings);
            },
          ),
          const Divider(),
          BlocBuilder<AppBloc, AppState>(
            builder: (context, appState) {
              final isDark = appState.themeMode == ThemeMode.dark;
              return ListTile(
                leading: Icon(isDark
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded),
                title: Text(isDark
                    ? context.tr('light_theme')
                    : context.tr('dark_theme')),
                onTap: () {
                  final nextMode = isDark ? ThemeMode.light : ThemeMode.dark;
                  context.read<AppBloc>().add(AppThemeModeChanged(nextMode));
                },
              );
            },
          ),
          // Phase 7E: quick language toggle (full picker in Settings).
          BlocBuilder<AppBloc, AppState>(
            builder: (context, appState) {
              final isUrdu = appState.language == AppLanguage.ur;
              return ListTile(
                leading: const Icon(Icons.language_rounded),
                title: Text(context.tr('language')),
                subtitle: Text(isUrdu ? 'اردو' : 'English'),
                trailing: Text(isUrdu ? 'English' : 'اردو'),
                onTap: () {
                  context.read<AppBloc>().add(AppLanguageChanged(
                      isUrdu ? AppLanguage.en : AppLanguage.ur));
                },
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: Colors.red),
            title: Text(context.tr('logout'),
                style: const TextStyle(color: Colors.red)),
            onTap: () => _showLogoutDialog(context),
          ),
        ],
      ),
    );
  }
}
