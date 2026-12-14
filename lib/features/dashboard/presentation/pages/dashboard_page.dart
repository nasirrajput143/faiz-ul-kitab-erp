import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'dart:async';

import 'package:faiz_ul_kitab/core/cache/offline_banner.dart';
import 'package:faiz_ul_kitab/core/export/id_cert_actions.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/core/cache/offline_cache.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/presentation/widgets/upcoming_events_widget.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/utils/hijri_date.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_bloc.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_event.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_state.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_state.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/widgets/stat_card_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => DashboardBloc(
        repository: DashboardRepositoryImpl(
          localDataSource: DashboardLocalDataSourceImpl(),
          remoteDataSource: DashboardRemoteDataSourceImpl(),
        ),
      )..add(LoadDashboardData()),
      child: const DashboardView(),
    );
  }
}

class DashboardView extends StatelessWidget {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1100;
    final isTablet = screenWidth >= 650 && screenWidth < 1100;
    final gridCrossAxisCount = isDesktop ? 4 : (isTablet ? 3 : 2);
    final gridChildAspectRatio = isDesktop ? 1.8 : (isTablet ? 1.6 : 1.45);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('dashboard_title')),
        actions: [
          BlocBuilder<AppBloc, AppState>(
            builder: (context, appState) {
              final isDark = appState.themeMode == ThemeMode.dark;
              return IconButton(
                icon: Icon(isDark
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded),
                tooltip: isDark
                    ? context.tr('switch_to_light')
                    : context.tr('switch_to_dark'),
                onPressed: () {
                  final nextMode = isDark ? ThemeMode.light : ThemeMode.dark;
                  context.read<AppBloc>().add(AppThemeModeChanged(nextMode));
                },
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              context.read<DashboardBloc>().add(RefreshDashboardData());
            },
          ),
        ],
      ),
      body: BlocConsumer<DashboardBloc, DashboardState>(
        listener: (context, state) {
          // Phase 7D: cache the summary for offline viewing.
          if (state is DashboardLoaded) {
            final st = state.stats;
            unawaited(DashboardCache.save({
              'total_students': st.totalStudents,
              'total_staff': st.totalStaff,
              'monthly_fee_collected': st.monthlyFeeCollected,
              'outstanding_fees': st.outstandingFees,
              'hifz_students_count': st.hifzStudentsCount,
            }));
          }
        },
        builder: (context, state) {
          if (state is DashboardLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is DashboardError) {
            // Offline: show the last cached summary with a banner
            // instead of a dead end, when one exists.
            return FutureBuilder<CacheEntry?>(
              future: DashboardCache.read(),
              builder: (context, snap) {
                final entry = snap.data;
                final payload = entry?.payload;
                if (entry == null || payload is! Map) {
                  return AppErrorWidget(
                    message: state.message,
                    onRetry: () {
                      context.read<DashboardBloc>().add(LoadDashboardData());
                    },
                  );
                }
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    OfflineBanner(
                      savedAt: entry.savedAt,
                      onRetry: () {
                        context.read<DashboardBloc>().add(LoadDashboardData());
                      },
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.tr('dashboard_title'),
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Text(
                                '${context.tr('total_students')}: ${payload['total_students'] ?? '-'}'),
                            Text(
                                '${context.tr('total_teachers')}: ${payload['total_staff'] ?? '-'}'),
                            Text(
                                '${context.tr('fee_collected')}: ${payload['monthly_fee_collected'] ?? '-'}'),
                            Text(
                                '${context.tr('outstanding_dues')}: ${payload['outstanding_fees'] ?? '-'}'),
                            Text(
                                '${context.tr('hifz_department')}: ${payload['hifz_students_count'] ?? '-'}'),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          }

          if (state is DashboardLoaded) {
            final stats = state.stats;
            return RefreshIndicator(
              onRefresh: () async {
                context.read<DashboardBloc>().add(RefreshDashboardData());
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Professional Super Admin Hero Header
                    PortalHeroHeader(
                      title: context.tr('dashboard_hero_title'),
                      subtitle: context.tr('dashboard_hero_subtitle'),
                      roleBadge: context.tr('super_admin'),
                      icon: Icons.admin_panel_settings_rounded,
                    ),
                    const SizedBox(height: 10),
                    // Phase 7E: Gregorian + Hijri date (tabular calendar,
                    // ±1 day vs Umm al-Qura/moon sighting).
                    Row(
                      children: [
                        Icon(Icons.calendar_month_rounded,
                            size: 18, color: theme.primaryColor),
                        const SizedBox(width: 6),
                        HijriDateLabel(
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Phase 7A: upcoming calendar events (hides itself
                    // when there are none or before the SQL is run).
                    const UpcomingEventsWidget(),
                    const SizedBox(height: 20),

                    // 2. Grouped module shortcuts (v1.2.1): every
                    // Phase 6/7 module is reachable from the dashboard,
                    // grouped Academics / Finance / Operations with
                    // the same role visibility as the drawer + router.
                    BlocBuilder<AuthBloc, AuthState>(
                      builder: (context, authState) {
                        final role = authState is AuthenticatedState
                            ? authState.user.role
                            : UserRole.admin;
                        final isAdmin = role == UserRole.admin;
                        final isAdminOrPrincipal =
                            isAdmin || role == UserRole.principal;
                        final isFinanceRole =
                            isAdminOrPrincipal || role == UserRole.accountant;

                        ShortcutItem tile(
                          String key,
                          String urduLabel,
                          IconData icon,
                          Color color,
                          VoidCallback onTap, {
                          String? badge,
                        }) {
                          return ShortcutItem(
                            label: context.tr(key),
                            urduLabel: context.isUrdu ? null : urduLabel,
                            icon: icon,
                            color: color,
                            badgeText: badge,
                            onTap: onTap,
                          );
                        }

                        void go(String route) => context.pushNamed(route);

                        final academics = <ShortcutItem>[
                          tile(
                              'students_list',
                              'طلباء ڈائریکٹری',
                              Icons.school_rounded,
                              AppColors.primary,
                              () => go(RouteNames.studentsList),
                              badge: '${stats.totalStudents}'),
                          if (isAdminOrPrincipal)
                            tile(
                                'admissions',
                                'داخلے',
                                Icons.how_to_reg_rounded,
                                Colors.teal.shade800,
                                () => go(RouteNames.admissions)),
                          tile(
                              'faculty_staff',
                              'اساتذہ و عملہ',
                              Icons.badge_rounded,
                              Colors.indigo,
                              () => go(RouteNames.teachersList),
                              badge: '${stats.totalStaff}'),
                          tile(
                              'classes_promotion',
                              'کلاسز و ترقی',
                              Icons.class_rounded,
                              Colors.deepPurple,
                              () => go(RouteNames.structureManagement)),
                          tile(
                              'attendance',
                              'حاضری ریکارڈ',
                              Icons.fact_check_rounded,
                              Colors.teal,
                              () => go(RouteNames.attendanceSummary),
                              badge: '${stats.studentAttendancePercentage}%'),
                          tile(
                              'hifz_progress',
                              'حفظ و ناظرہ',
                              Icons.menu_book_rounded,
                              AppColors.accent,
                              () => go(RouteNames.hifzProgress),
                              badge: '${stats.hifzStudentsCount}'),
                          tile('exams', 'امتحانات', Icons.assignment_rounded,
                              Colors.purple, () => go(RouteNames.exams)),
                          tile(
                              'exam_results',
                              'امتحانی نتائج',
                              Icons.grade_rounded,
                              Colors.purple.shade300,
                              () => go(RouteNames.academicResults)),
                          tile(
                              'timetable',
                              'نظام الاوقات',
                              Icons.schedule_rounded,
                              Colors.blue,
                              () => go(RouteNames.timetableSchedule)),
                          tile('library', 'لائبریری',
                              Icons.local_library_rounded, Colors.brown.shade600,
                              () => go(RouteNames.library)),
                          if (isFinanceRole)
                            tile(
                                'id_cards_certificates',
                                'شناختی کارڈ و اسناد',
                                Icons.workspace_premium_rounded,
                                Colors.brown,
                                () => _showIdCardsCertificates(context)),
                        ];

                        final finance = <ShortcutItem>[
                          if (isFinanceRole) ...[
                            tile(
                                'finance_ledger',
                                'مالیات و کھاتہ',
                                Icons.account_balance_wallet_rounded,
                                Colors.green.shade700,
                                () => go(RouteNames.financeOverview)),
                            tile(
                                'fee_vouchers',
                                'فیس واؤچر',
                                Icons.receipt_long_rounded,
                                Colors.amber.shade900,
                                () => go(RouteNames.feeVouchers),
                                badge: stats.outstandingFees > 0
                                    ? formatPkrCompact(stats.outstandingFees)
                                    : null),
                            tile(
                                'payroll',
                                'تنخواہیں',
                                Icons.payments_rounded,
                                Colors.teal.shade700,
                                () => go(RouteNames.payroll)),
                            tile(
                                'donations_zakat',
                                'عطیات و زکوٰۃ',
                                Icons.volunteer_activism_rounded,
                                Colors.pink.shade700,
                                () => go(RouteNames.donations)),
                          ],
                          tile(
                              'reports_export',
                              'رپورٹس و اعدادوشمار',
                              Icons.analytics_rounded,
                              Colors.deepOrange,
                              () => go(RouteNames.reportsOverview)),
                        ];

                        final operations = <ShortcutItem>[
                          tile(
                              'calendar',
                              'کیلنڈر',
                              Icons.calendar_month_rounded,
                              Colors.blue.shade700,
                              () => go(RouteNames.calendar)),
                          if (role != UserRole.accountant)
                            tile(
                                'leave_applications',
                                'رخصت کی درخواستیں',
                                Icons.event_note_rounded,
                                Colors.orange.shade800,
                                () => go(RouteNames.leaveApplications),
                                badge: isAdminOrPrincipal &&
                                        stats.pendingLeaveCount > 0
                                    ? '${stats.pendingLeaveCount}'
                                    : null),
                          tile(
                              'notices',
                              'اعلانات',
                              Icons.campaign_rounded,
                              Colors.cyan.shade800,
                              () => go(RouteNames.notices)),
                          if (isAdminOrPrincipal) ...[
                            tile(
                                'import',
                                'امپورٹ کریں',
                                Icons.upload_file_rounded,
                                Colors.indigo.shade400,
                                () => go(RouteNames.dataImport)),
                            tile(
                                'reminder_center',
                                'یاددہانی مرکز',
                                Icons.notifications_active_rounded,
                                Colors.deepOrange.shade700,
                                () => go(RouteNames.reminders)),
                            tile(
                                'audit_log',
                                'آڈٹ لاگ',
                                Icons.fact_check_outlined,
                                Colors.blueGrey.shade700,
                                () => go(RouteNames.auditLog)),
                          ],
                          if (isAdmin)
                            tile(
                                'backup',
                                'بیک اپ',
                                Icons.backup_rounded,
                                Colors.green.shade900,
                                () => go(RouteNames.backupExport)),
                          tile(
                              'system_settings',
                              'ترتیبات',
                              Icons.settings_rounded,
                              Colors.blueGrey,
                              () => go(RouteNames.settings)),
                        ];

                        Widget section(String key, List<ShortcutItem> items) {
                          if (items.isEmpty) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr(key),
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 12),
                              PortalShortcutGrid(items: items),
                              const SizedBox(height: 20),
                            ],
                          );
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            section('academics_section', academics),
                            section('finance_section', finance),
                            section('operations_section', operations),
                          ],
                        );
                      },
                    ),

                    // 3. Top Primary Metric Cards Grid
                    Text(
                      context.tr('metrics_overview'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    GridView.count(
                      crossAxisCount: gridCrossAxisCount,
                      childAspectRatio: gridChildAspectRatio,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        StatCardWidget(
                          title: context.tr('total_students'),
                          value: '${stats.totalStudents}',
                          icon: Icons.school_rounded,
                          color: theme.primaryColor,
                          onTap: () =>
                              context.pushNamed(RouteNames.studentsList),
                        ),
                        StatCardWidget(
                          title: context.tr('teachers_staff_short'),
                          value: '${stats.totalStaff}',
                          icon: Icons.badge_rounded,
                          color: Colors.indigo,
                          onTap: () =>
                              context.pushNamed(RouteNames.teachersList),
                        ),
                        StatCardWidget(
                          title: context.tr('todays_attendance'),
                          value: '${stats.studentAttendancePercentage}%',
                          icon: Icons.fact_check_rounded,
                          color: Colors.teal,
                          onTap: () =>
                              context.pushNamed(RouteNames.attendanceSummary),
                        ),
                        StatCardWidget(
                          title: context.tr('monthly_collection'),
                          value: formatPkrCompact(stats.monthlyFeeCollected),
                          icon: Icons.account_balance_wallet_rounded,
                          color: Colors.green.shade700,
                          onTap: () =>
                              context.pushNamed(RouteNames.financeOverview),
                        ),
                        StatCardWidget(
                          title: context.tr('hifz_dept_progress'),
                          value:
                              '${stats.hifzStudentsCount} ${context.tr('enrolled')}',
                          icon: Icons.menu_book_rounded,
                          color: Colors.amber.shade800,
                          onTap: () =>
                              context.pushNamed(RouteNames.hifzProgress),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // 4. Attendance Analytics
                    _buildAttendanceAnalytics(context, theme, stats),
                    const SizedBox(height: 20),

                    // 5. Hifz Progress Tracker
                    _buildHifzProgressTracker(context, theme, stats),
                    const SizedBox(height: 20),

                    // 6. Finance Overview
                    _buildFinanceOverview(context, theme, stats),
                    const SizedBox(height: 20),

                    // 7. Notice Board
                    _buildNoticeBoard(context, theme, stats.notices),
                    const SizedBox(height: 20),

                    // 8. Recent Activities Feed
                    _buildRecentActivities(
                        context, theme, stats.recentActivities),
                  ],
                ),
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }

  /// ID cards / certificates live in dialogs (no dedicated route),
  /// so the dashboard tile opens a small chooser reusing the same
  /// actions as the student list and drawer.
  void _showIdCardsCertificates(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.badge_rounded),
              title: Text(sheetContext.tr('id_cards')),
              onTap: () {
                Navigator.pop(sheetContext);
                showBulkStudentIdCardsDialog(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.workspace_premium_rounded),
              title: Text(sheetContext.tr('certificates')),
              onTap: () {
                Navigator.pop(sheetContext);
                showCertificateDialog(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceAnalytics(
      BuildContext context, ThemeData theme, dynamic stats) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(context.tr('attendance_analytics'),
                    style: theme.textTheme.titleMedium),
                IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded),
                  tooltip: context.tr('attendance'),
                  onPressed: () =>
                      context.pushNamed(RouteNames.attendanceSummary),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildProgressRow(context, context.tr('student_attendance'),
                stats.studentAttendancePercentage, Colors.teal),
            const SizedBox(height: 12),
            _buildProgressRow(context, context.tr('staff_attendance'),
                stats.staffAttendancePercentage, Colors.indigo),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressRow(
      BuildContext context, String title, double percentage, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodyMedium),
            Text('${percentage.toStringAsFixed(1)}%',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: percentage / 100,
          backgroundColor: color.withOpacity(0.15),
          color: color,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }

  Widget _buildHifzProgressTracker(
      BuildContext context, ThemeData theme, dynamic stats) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(context.tr('hifz_department'),
                    style: theme.textTheme.titleMedium),
                IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded),
                  tooltip: context.tr('hifz_tracker'),
                  onPressed: () => context.pushNamed(RouteNames.hifzProgress),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _buildHifzStatTile(
                    context,
                    context.tr('enrolled_students'),
                    '${stats.hifzStudentsCount}',
                    Colors.amber.shade900,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildHifzStatTile(
                    context,
                    context.tr('huffaz_this_month'),
                    '${stats.hifzCompletionsThisMonth}',
                    Colors.green.shade800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHifzStatTile(
      BuildContext context, String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(title, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _buildFinanceOverview(
      BuildContext context, ThemeData theme, dynamic stats) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(context.tr('finance_overview'),
                    style: theme.textTheme.titleMedium),
                IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded),
                  tooltip: context.tr('finance_accounts'),
                  onPressed: () =>
                      context.pushNamed(RouteNames.financeOverview),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('collected_this_month'),
                          style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(formatPkr(stats.monthlyFeeCollected),
                          style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('outstanding_dues'),
                          style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(formatPkr(stats.outstandingFees),
                          style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.red.shade700,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoticeBoard(
      BuildContext context, ThemeData theme, List<String> notices) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(context.tr('notice_board'),
                style: theme.textTheme.titleMedium),
            TextButton(
              onPressed: () => context.pushNamed(RouteNames.notices),
              child: Text(context.tr('view_all')),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          elevation: 1,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: notices.isEmpty
              ? ListTile(
                  leading:
                      const Icon(Icons.campaign_rounded, color: Colors.grey),
                  title: Text(context.tr('no_notices')),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: notices.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    return ListTile(
                      leading: Icon(Icons.campaign_rounded,
                          color: theme.primaryColor),
                      title: Text(notices[index],
                          style: theme.textTheme.bodyMedium),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildRecentActivities(
      BuildContext context, ThemeData theme, List<String> activities) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.tr('recent_activity'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        Card(
          elevation: 1,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: activities.isEmpty
              ? ListTile(
                  leading: const Icon(Icons.history_rounded,
                      size: 20, color: Colors.grey),
                  title: Text(context.tr('no_recent_activity')),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: activities.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    return ListTile(
                      leading: const Icon(Icons.history_rounded,
                          size: 20, color: Colors.grey),
                      title: Text(activities[index],
                          style: theme.textTheme.bodyMedium),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
