import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/export/csv_export.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_local_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/repositories/hifz_repository_impl.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_bloc.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_event.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_state.dart';

import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';

class HifzProgressListPage extends StatelessWidget {
  final String? initialSection;

  const HifzProgressListPage({super.key, this.initialSection});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => HifzBloc(
        repository: HifzRepositoryImpl(
          localDataSource: HifzLocalDataSourceImpl(),
          remoteDataSource: HifzRemoteDataSourceImpl(),
        ),
      )..add(LoadHifzRecords()),
      child: HifzProgressListView(initialSection: initialSection),
    );
  }
}

class HifzProgressListView extends StatefulWidget {
  final String? initialSection;

  const HifzProgressListView({super.key, this.initialSection});

  @override
  State<HifzProgressListView> createState() => _HifzProgressListViewState();
}

class _HifzProgressListViewState extends State<HifzProgressListView> {
  final TextEditingController _searchController = TextEditingController();
  late String _selectedSection;

  @override
  void initState() {
    super.initState();
    _selectedSection = widget.initialSection ?? 'ALL';
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedSection = 'ALL';
    });
  }

  void _selectSection(String sec) {
    setState(() {
      _selectedSection = sec;
    });
  }

  void _confirmDeleteRecord(BuildContext context, dynamic record) {
    final bloc = context.read<HifzBloc>();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Hifz Record?'),
        content: Text('Delete this Hifz record for ${record.studentName} '
            '(${record.rollNumber})? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              bloc.add(DeleteHifzRecordEvent(record.id as String));
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authState = context.watch<AuthBloc>().state;
    final role = authState is AuthenticatedState ? authState.user.role : null;
    final canDelete = role == UserRole.admin ||
        role == UserRole.principal ||
        role == UserRole.teacher;
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 1100;
    final isTablet = width >= 650 && width < 1100;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedSection == 'HUFFAZ'
              ? 'Completed Huffaz Registry / حفاظِ کرام'
              : _selectedSection == 'MEMORIZERS'
                  ? 'Active Memorizers / زیرِ تعلیم حفاظ'
                  : _selectedSection == 'MUMTAZ'
                      ? 'Mumtaz Performers / ممتاز کارکردگی'
                      : 'Hifz-ul-Quran Management / شعبہ حفظ',
        ),
        actions: [
          CsvExportButton(
            tooltip: 'Export hifz records (CSV)',
            onPressed: () {
              final state = context.read<HifzBloc>().state;
              final records = state is HifzRecordsLoaded
                  ? state.records
                  : const <HifzRecord>[];
              exportCsvWithFeedback(
                context,
                filename: exportCsvFilename('hifz_records'),
                content: hifzRecordsToCsv(records),
                rowCount: records.length,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: () {
              context.read<HifzBloc>().add(LoadHifzRecords());
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            tooltip: 'Record Daily Sabaq',
            onPressed: () => context.pushNamed(RouteNames.hifzRecord),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.pushNamed(RouteNames.hifzRecord),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Record Sabaq / سبق اندراج'),
      ),
      body: BlocBuilder<HifzBloc, HifzState>(
        builder: (context, state) {
          if (state is HifzLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is HifzError) {
            return AppErrorWidget(
              message: state.message,
              onRetry: () {
                context.read<HifzBloc>().add(LoadHifzRecords());
              },
            );
          }

          if (state is HifzRecordsLoaded) {
            final allRecords = state.records;
            final totalStudents = allRecords.length;
            final completedHuffaz =
                allRecords.where((r) => r.isCompletedHafiz).length;
            final mumtazCount = allRecords
                .where((r) => r.grade.name.toLowerCase().contains('mumtaz'))
                .length;
            final activeMemorizers = totalStudents - completedHuffaz;

            final query = _searchController.text.toLowerCase();
            final filtered = allRecords.where((r) {
              if (_selectedSection == 'HUFFAZ' && !r.isCompletedHafiz)
                return false;
              if (_selectedSection == 'MEMORIZERS' && r.isCompletedHafiz)
                return false;
              if (_selectedSection == 'MUMTAZ' &&
                  !r.grade.name.toLowerCase().contains('mumtaz')) return false;

              if (query.isNotEmpty) {
                return r.studentName.toLowerCase().contains(query) ||
                    r.rollNumber.toLowerCase().contains(query) ||
                    r.sabaq.toLowerCase().contains(query) ||
                    r.currentPara.toString().contains(query);
              }
              return true;
            }).toList();

            return RefreshIndicator(
              onRefresh: () async {
                context.read<HifzBloc>().add(LoadHifzRecords());
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const PortalHeroHeader(
                      title: 'Hifz-ul-Quran Management Portal',
                      subtitle:
                          'Daily Sabaq, Sabqi, Manzil & Memorization Tracker',
                      roleBadge: 'PORTAL / شعبہ حفظ القرآن',
                      icon: Icons.auto_stories_rounded,
                    ),
                    const SizedBox(height: 20),
                    _buildHifzStats(context, theme, totalStudents,
                        activeMemorizers, completedHuffaz, mumtazCount),
                    const SizedBox(height: 20),
                    Text(
                      'Hifz Operations & Sections / شعبہ جاتی خدمات',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    PortalShortcutGrid(
                      items: [
                        ShortcutItem(
                          label: 'All Hifz Records',
                          urduLabel: 'تمام ریکارڈز',
                          icon: Icons.menu_book_rounded,
                          color: _selectedSection == 'ALL'
                              ? AppColors.primary
                              : Colors.teal.shade700,
                          badgeText: '$totalStudents',
                          onTap: () {
                            if (_selectedSection != 'ALL' &&
                                Navigator.of(context).canPop()) {
                              context.pop();
                            } else {
                              _selectSection('ALL');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Daily Sabaq Entry',
                          urduLabel: 'روزانہ سبق اندراج',
                          icon: Icons.edit_calendar_rounded,
                          color: AppColors.accent,
                          onTap: () => context.pushNamed(RouteNames.hifzRecord),
                        ),
                        ShortcutItem(
                          label: 'Active Memorizers',
                          urduLabel: 'زیرِ تعلیم طلباء',
                          icon: Icons.psychology_rounded,
                          color: _selectedSection == 'MEMORIZERS'
                              ? Colors.indigo
                              : Colors.indigo.shade600,
                          badgeText: '$activeMemorizers',
                          onTap: () {
                            if (_selectedSection == 'ALL') {
                              context.pushNamed(RouteNames.hifzProgress,
                                  queryParameters: {'section': 'MEMORIZERS'});
                            } else {
                              _selectSection('MEMORIZERS');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Completed Huffaz',
                          urduLabel: 'حفاظِ کرام',
                          icon: Icons.workspace_premium_rounded,
                          color: _selectedSection == 'HUFFAZ'
                              ? const Color(0xFFD4AF37)
                              : Colors.amber.shade800,
                          badgeText: '$completedHuffaz',
                          onTap: () {
                            if (_selectedSection == 'ALL') {
                              context.pushNamed(RouteNames.hifzProgress,
                                  queryParameters: {'section': 'HUFFAZ'});
                            } else {
                              _selectSection('HUFFAZ');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Mumtaz Grades',
                          urduLabel: 'ممتاز کارکردگی',
                          icon: Icons.star_rounded,
                          color: _selectedSection == 'MUMTAZ'
                              ? Colors.green.shade800
                              : Colors.green.shade600,
                          badgeText: '$mumtazCount',
                          onTap: () {
                            if (_selectedSection == 'ALL') {
                              context.pushNamed(RouteNames.hifzProgress,
                                  queryParameters: {'section': 'MUMTAZ'});
                            } else {
                              _selectSection('MUMTAZ');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Hifz Reports',
                          urduLabel: 'حفظ رپورٹس',
                          icon: Icons.analytics_rounded,
                          color: Colors.purple.shade700,
                          onTap: () =>
                              context.pushNamed(RouteNames.reportsOverview),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Hifz Daily Records / یومیہ کارکردگی شیٹ',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_selectedSection != 'ALL' ||
                            _searchController.text.isNotEmpty)
                          TextButton.icon(
                            icon: const Icon(Icons.filter_alt_off_rounded,
                                size: 16),
                            label: const Text('Reset Filter'),
                            onPressed: _clearFilters,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search by student name, roll #, or sabaq...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                      ),
                      onChanged: (query) {
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: theme.primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Active Section: $_selectedSection',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: theme.primaryColor),
                          ),
                          Text(
                            'Found: ${filtered.length} Students',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.menu_book_rounded,
                                  size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              const Text(
                                  'No Hifz records found for current section.'),
                              const SizedBox(height: 8),
                              TextButton(
                                  onPressed: _clearFilters,
                                  child: const Text('Show All Records')),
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
                          childAspectRatio: isDesktop ? 1.6 : 1.45,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          return _buildHifzRecordCard(
                              context, theme, filtered[index], canDelete);
                        },
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          return _buildHifzRecordCard(
                              context, theme, filtered[index], canDelete);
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

  Widget _buildHifzRecordCard(
      BuildContext context, ThemeData theme, dynamic record, bool canDelete) {
    final progressPercent = (record.totalParasCompleted / 30.0).clamp(0.0, 1.0);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          context.pushNamed(
            RouteNames.studentProfile,
            pathParameters: {'id': record.studentId},
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: record.isCompletedHafiz
                        ? Colors.amber.shade700
                        : theme.primaryColor,
                    foregroundColor: Colors.white,
                    child: Icon(
                      record.isCompletedHafiz
                          ? Icons.workspace_premium_rounded
                          : Icons.menu_book_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.studentName,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Roll #${record.rollNumber} • Para ${record.currentPara}',
                          style: TextStyle(
                              color: Colors.grey.shade700, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Text(
                      record.grade.toString().split('.').last.toUpperCase(),
                      style: TextStyle(
                        color: Colors.green.shade800,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.trending_up_rounded),
                    tooltip: 'Hifz Progress / پیش رفت',
                    onPressed: () => context.pushNamed(
                      RouteNames.hifzStudentProgress,
                      queryParameters: {
                        'studentId': record.studentId as String,
                        'roll': record.rollNumber as String,
                        'name': record.studentName as String,
                      },
                    ),
                  ),
                  if (canDelete)
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      tooltip: 'Delete record',
                      onPressed: () => _confirmDeleteRecord(context, record),
                    ),
                ],
              ),
              const Divider(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Sabaq: ${record.sabaq}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sabqi: ${record.sabqi}',
                      style:
                          TextStyle(color: Colors.grey.shade800, fontSize: 12),
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('Manzil: ${record.manzil}',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progressPercent,
                        backgroundColor: Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          record.isCompletedHafiz
                              ? Colors.amber.shade700
                              : AppColors.accent,
                        ),
                        minHeight: 6,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${record.totalParasCompleted}/30 Paras',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHifzStats(
    BuildContext context,
    ThemeData theme,
    int total,
    int active,
    int completed,
    int mumtaz,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.primaryColor.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.primaryColor.withOpacity(0.15)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem('Total Hifz', '$total', theme.primaryColor),
          _buildStatDivider(),
          _buildStatItem('Active Students', '$active', Colors.indigo.shade700),
          _buildStatDivider(),
          _buildStatItem('Huffaz', '$completed', const Color(0xFFB8860B)),
          _buildStatDivider(),
          _buildStatItem('Mumtaz Grade', '$mumtaz', Colors.green.shade800),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value,
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 16, color: color)),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(fontSize: 10, color: Colors.grey.shade700)),
      ],
    );
  }

  Widget _buildStatDivider() {
    return Container(height: 26, width: 1, color: Colors.grey.shade300);
  }
}
