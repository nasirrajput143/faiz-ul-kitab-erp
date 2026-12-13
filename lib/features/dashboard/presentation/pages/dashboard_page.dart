import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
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
        title: const Text('Faiz-ul-Kitab Executive ERP'),
        actions: [
          BlocBuilder<AppBloc, AppState>(
            builder: (context, appState) {
              final isDark = appState.themeMode == ThemeMode.dark;
              return IconButton(
                icon: Icon(isDark
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded),
                tooltip:
                    isDark ? 'Switch to Light Theme' : 'Switch to Dark Theme',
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
      body: BlocBuilder<DashboardBloc, DashboardState>(
        builder: (context, state) {
          if (state is DashboardLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is DashboardError) {
            return AppErrorWidget(
              message: state.message,
              onRetry: () {
                context.read<DashboardBloc>().add(LoadDashboardData());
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
                    const PortalHeroHeader(
                      title: 'Assalamu Alaikum, Administrator',
                      subtitle:
                          'Faiz-ul-Kitab Educational Complex • Executive Hub',
                      roleBadge: 'SUPER ADMIN / منتظمِ اعلٰی',
                      icon: Icons.admin_panel_settings_rounded,
                    ),
                    const SizedBox(height: 24),

                    // 2. 10-Tile Master Quick Action Shortcut Matrix
                    Text(
                      'Institutional Quick Actions / فوری انتظامی سہولیات',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    PortalShortcutGrid(
                      items: [
                        ShortcutItem(
                          label: 'Students List',
                          urduLabel: 'طلباء ڈائریکٹری',
                          icon: Icons.school_rounded,
                          color: AppColors.primary,
                          badgeText: '${stats.totalStudents}',
                          onTap: () =>
                              context.pushNamed(RouteNames.studentsList),
                        ),
                        ShortcutItem(
                          label: 'Faculty / Staff',
                          urduLabel: 'اساتذہ و عملہ',
                          icon: Icons.badge_rounded,
                          color: Colors.indigo,
                          badgeText: '${stats.totalStaff}',
                          onTap: () =>
                              context.pushNamed(RouteNames.teachersList),
                        ),
                        ShortcutItem(
                          label: 'Attendance',
                          urduLabel: 'حاضری ریکارڈ',
                          icon: Icons.fact_check_rounded,
                          color: Colors.teal,
                          badgeText: '${stats.studentAttendancePercentage}%',
                          onTap: () =>
                              context.pushNamed(RouteNames.attendanceSummary),
                        ),
                        ShortcutItem(
                          label: 'Hifz Progress',
                          urduLabel: 'حفظ و ناظرہ',
                          icon: Icons.menu_book_rounded,
                          color: AppColors.accent,
                          badgeText: '${stats.hifzStudentsCount}',
                          onTap: () =>
                              context.pushNamed(RouteNames.hifzProgress),
                        ),
                        ShortcutItem(
                          label: 'Exam Results',
                          urduLabel: 'امتحانی نتائج',
                          icon: Icons.grade_rounded,
                          color: Colors.purple,
                          onTap: () =>
                              context.pushNamed(RouteNames.academicResults),
                        ),
                        ShortcutItem(
                          label: 'Timetable',
                          urduLabel: 'نظام الاوقات',
                          icon: Icons.schedule_rounded,
                          color: Colors.blue,
                          onTap: () =>
                              context.pushNamed(RouteNames.timetableSchedule),
                        ),
                        ShortcutItem(
                          label: 'Finance & Ledger',
                          urduLabel: 'مالیات و کھاتہ',
                          icon: Icons.account_balance_wallet_rounded,
                          color: Colors.green.shade700,
                          onTap: () =>
                              context.pushNamed(RouteNames.financeOverview),
                        ),
                        ShortcutItem(
                          label: 'Fee Vouchers',
                          urduLabel: 'فیس واؤچر',
                          icon: Icons.receipt_long_rounded,
                          color: Colors.amber.shade900,
                          onTap: () =>
                              context.pushNamed(RouteNames.feeVouchers),
                        ),
                        ShortcutItem(
                          label: 'Reports & Export',
                          urduLabel: 'رپورٹس و اعدادوشمار',
                          icon: Icons.analytics_rounded,
                          color: Colors.deepOrange,
                          onTap: () =>
                              context.pushNamed(RouteNames.reportsOverview),
                        ),
                        ShortcutItem(
                          label: 'System Settings',
                          urduLabel: 'ترتیبات',
                          icon: Icons.settings_rounded,
                          color: Colors.blueGrey,
                          onTap: () => context.pushNamed(RouteNames.settings),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // 3. Top Primary Metric Cards Grid
                    Text(
                      'Executive Metrics Overview / ادارتی اعدادوشمار',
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
                          title: 'Total Students',
                          value: '${stats.totalStudents}',
                          icon: Icons.school_rounded,
                          color: theme.primaryColor,
                          onTap: () =>
                              context.pushNamed(RouteNames.studentsList),
                        ),
                        StatCardWidget(
                          title: 'Teachers / Staff',
                          value: '${stats.totalStaff}',
                          icon: Icons.badge_rounded,
                          color: Colors.indigo,
                          onTap: () =>
                              context.pushNamed(RouteNames.teachersList),
                        ),
                        StatCardWidget(
                          title: "Today's Attendance",
                          value: '${stats.studentAttendancePercentage}%',
                          icon: Icons.fact_check_rounded,
                          color: Colors.teal,
                          onTap: () =>
                              context.pushNamed(RouteNames.attendanceSummary),
                        ),
                        StatCardWidget(
                          title: 'Monthly Collection',
                          value:
                              'Rs. ${(stats.monthlyFeeCollected / 1000).toStringAsFixed(0)}K',
                          icon: Icons.account_balance_wallet_rounded,
                          color: Colors.green.shade700,
                          onTap: () =>
                              context.pushNamed(RouteNames.financeOverview),
                        ),
                        StatCardWidget(
                          title: 'Hifz Dept Progress',
                          value: '${stats.hifzStudentsCount} Enrolled',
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
                Text('Attendance Analytics',
                    style: theme.textTheme.titleMedium),
                IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded),
                  tooltip: 'Open Attendance Hub',
                  onPressed: () =>
                      context.pushNamed(RouteNames.attendanceSummary),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildProgressRow(context, 'Student Attendance',
                stats.studentAttendancePercentage, Colors.teal),
            const SizedBox(height: 12),
            _buildProgressRow(context, 'Staff Attendance',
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
                Text('Hifz Department Tracker',
                    style: theme.textTheme.titleMedium),
                IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded),
                  tooltip: 'Open Hifz Progress Tracker',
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
                    'Enrolled Students',
                    '${stats.hifzStudentsCount}',
                    Colors.amber.shade900,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildHifzStatTile(
                    context,
                    'Huffaz This Month',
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
                Text('Finance Overview', style: theme.textTheme.titleMedium),
                IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded),
                  tooltip: 'Open Finance & Accounts',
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
                      Text('Collected This Month',
                          style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                          'Rs. ${stats.monthlyFeeCollected.toStringAsFixed(0)}',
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
                      Text('Outstanding Dues',
                          style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text('Rs. ${stats.outstandingFees.toStringAsFixed(0)}',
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
            Text('Notice Board', style: theme.textTheme.titleMedium),
            TextButton(
              onPressed: () => context.pushNamed(RouteNames.notices),
              child: const Text('View All'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          elevation: 1,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: notices.isEmpty
              ? const ListTile(
                  leading: Icon(Icons.campaign_rounded, color: Colors.grey),
                  title: Text('No notices yet.'),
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
        Text('Recent System Log', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        Card(
          elevation: 1,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: activities.isEmpty
              ? const ListTile(
                  leading:
                      Icon(Icons.history_rounded, size: 20, color: Colors.grey),
                  title: Text('No recent activity yet.'),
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
