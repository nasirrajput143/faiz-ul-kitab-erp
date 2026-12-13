import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/datasources/reports_local_datasource.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/datasources/reports_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/repositories/reports_repository_impl.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/bloc/reports_bloc.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/bloc/reports_event.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/bloc/reports_state.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/widgets/report_card_widget.dart';

class ReportsOverviewPage extends StatelessWidget {
  const ReportsOverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ReportsBloc(
        repository: ReportsRepositoryImpl(
          localDataSource: ReportsLocalDataSourceImpl(),
          remoteDataSource: ReportsRemoteDataSourceImpl(),
        ),
      )..add(LoadReportsEvent()),
      child: const ReportsOverviewView(),
    );
  }
}

class ReportsOverviewView extends StatefulWidget {
  const ReportsOverviewView({super.key});

  @override
  State<ReportsOverviewView> createState() => _ReportsOverviewViewState();
}

class _ReportsOverviewViewState extends State<ReportsOverviewView> {
  ReportCategory? _selectedCategory;

  void _selectCategory(ReportCategory? cat) {
    setState(() => _selectedCategory = cat);
    context.read<ReportsBloc>().add(FilterReportsByCategoryEvent(cat));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 1024;
    final isTablet = width >= 650 && width < 1024;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & Analytics Hub / رپورٹس سینٹر'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              context.read<ReportsBloc>().add(LoadReportsEvent());
            },
          ),
        ],
      ),
      body: BlocBuilder<ReportsBloc, ReportsState>(
        builder: (context, state) {
          if (state is ReportsLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is ReportsError) {
            return AppErrorWidget(
              message: state.message,
              onRetry: () {
                context.read<ReportsBloc>().add(LoadReportsEvent());
              },
            );
          }

          if (state is ReportsLoaded) {
            final reports = state.reports;

            return RefreshIndicator(
              onRefresh: () async {
                context.read<ReportsBloc>().add(LoadReportsEvent());
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Portal Hero Header
                    const PortalHeroHeader(
                      title: 'Reports & Institutional Analytics',
                      subtitle:
                          'Comprehensive PDF/Excel Exports, Rosters & Audit Summaries',
                      roleBadge: 'PORTAL / شعبہ رپورٹس',
                      icon: Icons.analytics_rounded,
                    ),
                    const SizedBox(height: 20),

                    // 2. 6-Tile Category Shortcut Grid
                    Text(
                      'Report Categories & Export Centers / شعبہ جاتی رپورٹس',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    PortalShortcutGrid(
                      items: [
                        ShortcutItem(
                          label: 'All Reports',
                          urduLabel: 'تمام رپورٹس',
                          icon: Icons.all_inclusive_rounded,
                          color: _selectedCategory == null
                              ? AppColors.primary
                              : Colors.teal.shade700,
                          onTap: () => _selectCategory(null),
                        ),
                        ShortcutItem(
                          label: 'Academic Reports',
                          urduLabel: 'تعلیمی رپورٹس',
                          icon: Icons.school_rounded,
                          color: _selectedCategory == ReportCategory.academic
                              ? Colors.indigo
                              : Colors.indigo.shade600,
                          onTap: () => _selectCategory(ReportCategory.academic),
                        ),
                        ShortcutItem(
                          label: 'Financial Reports',
                          urduLabel: 'مالیاتی رپورٹس',
                          icon: Icons.account_balance_wallet_rounded,
                          color: _selectedCategory == ReportCategory.financial
                              ? Colors.green.shade800
                              : Colors.green.shade600,
                          onTap: () =>
                              _selectCategory(ReportCategory.financial),
                        ),
                        ShortcutItem(
                          label: 'Attendance Reports',
                          urduLabel: 'حاضری رپورٹس',
                          icon: Icons.fact_check_rounded,
                          color: _selectedCategory == ReportCategory.attendance
                              ? AppColors.accent
                              : const Color(0xFFD4AF37),
                          onTap: () =>
                              _selectCategory(ReportCategory.attendance),
                        ),
                        ShortcutItem(
                          label: 'Faculty Reports',
                          urduLabel: 'اساتذہ رپورٹس',
                          icon: Icons.badge_rounded,
                          color: _selectedCategory == ReportCategory.faculty
                              ? Colors.purple
                              : Colors.purple.shade700,
                          onTap: () => _selectCategory(ReportCategory.faculty),
                        ),
                        ShortcutItem(
                          label: 'Audit & Summary',
                          urduLabel: 'آڈٹ سمری',
                          icon: Icons.summarize_rounded,
                          color: Colors.blueGrey,
                          onTap: () => _selectCategory(null),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // 3. Active Section Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _selectedCategory == null
                              ? 'All Available Reports (${reports.length})'
                              : '${_selectedCategory!.name.toUpperCase()} Reports (${reports.length})',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        if (_selectedCategory != null)
                          TextButton.icon(
                            icon: const Icon(Icons.filter_alt_off_rounded,
                                size: 16),
                            label: const Text('Show All'),
                            onPressed: () => _selectCategory(null),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 4. Responsive Reports Grid / List Layout
                    if (reports.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32.0),
                          child: Column(
                            children: [
                              Icon(Icons.folder_open_rounded,
                                  size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              const Text('No reports found in this category.'),
                            ],
                          ),
                        ),
                      )
                    else if (isDesktop || isTablet)
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isDesktop ? 3 : 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: isDesktop ? 2.2 : 1.9,
                        ),
                        itemCount: reports.length,
                        itemBuilder: (context, index) {
                          return ReportCardWidget(report: reports[index]);
                        },
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: reports.length,
                        itemBuilder: (context, index) {
                          return ReportCardWidget(report: reports[index]);
                        },
                      ),
                    const SizedBox(height: 32),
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
}
