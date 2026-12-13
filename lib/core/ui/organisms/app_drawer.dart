import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/config/app_config.dart';
import 'package:faiz_ul_kitab/core/export/id_cert_actions.dart';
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
        title: const Text('Sign Out / لاگ آؤٹ'),
        content: const Text(
            'Are you sure you want to sign out of Faiz-ul-Kitab ERP?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context); // Close drawer
              context.read<AuthBloc>().add(SignOutEvent());
            },
            child:
                const Text('Sign Out', style: TextStyle(color: Colors.white)),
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
                              ? 'Switch to Light Theme'
                              : 'Switch to Dark Theme',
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
            title: const Text('Home'),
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
                      title: const Text('Teacher Portal'),
                      onTap: () {
                        Navigator.pop(context);
                        context.goNamed(RouteNames.teacherPortal);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.school_rounded),
                      title: const Text('My Students Directory'),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.teacherRoster);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.how_to_reg_rounded),
                      title: const Text('Daily Attendance'),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.markAttendance);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.class_rounded),
                      title: const Text('Classes & Subjects / کلاسز'),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.structureManagement);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.auto_stories_rounded),
                      title: const Text('Hifz Records'),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.hifzProgress);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.assignment_rounded),
                      title: const Text('Exams / امتحانات'),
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
                      title: const Text('Student Portal'),
                      onTap: () {
                        Navigator.pop(context);
                        context.goNamed(RouteNames.studentPortal);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.auto_stories_rounded),
                      title: const Text('Hifz Progress Tracker'),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.hifzProgress);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.fact_check_rounded),
                      title: const Text('My Attendance History'),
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
                      title: const Text('Parent Portal'),
                      onTap: () {
                        Navigator.pop(context);
                        context.goNamed(RouteNames.parentPortal);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.auto_stories_rounded),
                      title: const Text('Children Hifz Progress'),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.hifzProgress);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.fact_check_rounded),
                      title: const Text('Attendance History'),
                      onTap: () {
                        Navigator.pop(context);
                        context.pushNamed(RouteNames.attendanceSummary);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.receipt_long_rounded),
                      title: const Text('Fee Vouchers'),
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
                    title: const Text('Dashboard'),
                    onTap: () {
                      Navigator.pop(context);
                      context.goNamed(RouteNames.dashboard);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.school_rounded),
                    title: const Text('Students Directory'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.studentsList);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.badge_rounded),
                    title: const Text('Teachers & Staff'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.teachersList);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.account_balance_wallet_rounded),
                    title: const Text('Finance & Accounts'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.financeOverview);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.how_to_reg_rounded),
                    title: const Text('Attendance Management'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.markAttendance);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.auto_stories_rounded),
                    title: const Text('Hifz Progress Tracker'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.hifzProgress);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.receipt_long_rounded),
                    title: const Text('Fee Vouchers / واؤچرز'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.feeVouchers);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.account_tree_rounded),
                    title: const Text('Fee Structures / فیس اسٹرکچر'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.feeStructures);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.pending_actions_rounded),
                    title: const Text('Dues & Defaulters / بقایا جات'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.duesAgeing);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.volunteer_activism_rounded),
                    title: const Text('Donations / عطیات'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.donations);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.payments_rounded),
                    title: const Text('Payroll / تنخواہیں'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.payroll);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.class_rounded),
                    title: const Text('Classes & Subjects / کلاسز و مضامین'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.structureManagement);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.grade_rounded),
                    title: const Text('Exam Results / امتحانی نتائج'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.academicResults);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.assignment_rounded),
                    title: const Text('Exams / امتحانات'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.exams);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.schedule_rounded),
                    title: const Text('Timetable / نظام الاوقات'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.timetableSchedule);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.campaign_rounded),
                    title: const Text('Notices & Circulars / اعلانات'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.notices);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.workspace_premium_rounded),
                    title: const Text('Certificates / اسناد'),
                    onTap: () {
                      final rootContext =
                          Navigator.of(context, rootNavigator: true).context;
                      Navigator.pop(context);
                      showCertificateDialog(rootContext);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.analytics_rounded),
                    title: const Text('Reports & Analytics Hub'),
                    onTap: () {
                      Navigator.pop(context);
                      context.pushNamed(RouteNames.reportsOverview);
                    },
                  ),
                ],
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings_rounded),
            title: const Text('Settings & Profile'),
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
                    ? 'Light Theme / لائٹ تھیم'
                    : 'Dark Theme / ڈارک تھیم'),
                onTap: () {
                  final nextMode = isDark ? ThemeMode.light : ThemeMode.dark;
                  context.read<AppBloc>().add(AppThemeModeChanged(nextMode));
                },
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: Colors.red),
            title: const Text('Logout / لاگ آؤٹ',
                style: TextStyle(color: Colors.red)),
            onTap: () => _showLogoutDialog(context),
          ),
        ],
      ),
    );
  }
}
