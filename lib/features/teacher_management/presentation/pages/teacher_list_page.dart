import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/core/export/csv_export.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/export/id_cert_actions.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_local_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/repositories/teacher_repository_impl.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/repositories/teacher_repository.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_bloc.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_event.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/bloc/teacher_state.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/widgets/teacher_card_widget.dart';

import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';

class TeacherListPage extends StatelessWidget {
  final String? initialCategory;

  /// Optional repository override, used by tests. Defaults to the real
  /// Supabase-backed repository.
  final TeacherRepository? repository;

  const TeacherListPage({super.key, this.initialCategory, this.repository});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => TeacherBloc(
        repository: repository ??
            TeacherRepositoryImpl(
              localDataSource: TeacherLocalDataSourceImpl(),
              remoteDataSource: TeacherRemoteDataSourceImpl(),
              networkInfo: NetworkInfoImpl(),
            ),
      )..add(LoadTeachers()),
      child: TeacherListView(initialCategory: initialCategory),
    );
  }
}

class TeacherListView extends StatefulWidget {
  final String? initialCategory;

  const TeacherListView({super.key, this.initialCategory});

  @override
  State<TeacherListView> createState() => _TeacherListViewState();
}

class _TeacherListViewState extends State<TeacherListView> {
  final TextEditingController _searchController = TextEditingController();
  late String _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory ?? 'ALL';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TeacherBloc>().add(LoadTeachers());
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedCategory = 'ALL';
    });
    context.read<TeacherBloc>().add(LoadTeachers());
  }

  void _selectCategory(String cat) {
    setState(() {
      _selectedCategory = cat;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 1100;
    final isTablet = width >= 650 && width < 1100;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedCategory == 'HIFZ'
              ? 'Hifz Faculty / اساتذہ شعبہ حفظ'
              : _selectedCategory == 'ACADEMIC'
                  ? 'Academic Faculty / تدریسی اساتذہ'
                  : _selectedCategory == 'ADMIN'
                      ? 'Admin Staff / انتظامی عملہ'
                      : _selectedCategory == 'ACTIVE'
                          ? 'Active Faculty / حاضر اساتذہ'
                          : 'Faculty & Staff Management / اساتذہ و عملہ',
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.badge_rounded),
            tooltip: 'Teacher ID Cards / شناختی کارڈ',
            onSelected: (value) =>
                printAllTeacherIdCards(context, share: value == 'share'),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'print',
                child: Text('Print Teacher ID Cards'),
              ),
              PopupMenuItem(
                value: 'share',
                child: Text('Share Teacher ID Cards'),
              ),
            ],
          ),
          CsvExportButton(
            tooltip: 'Export teachers (CSV)',
            onPressed: () {
              final state = context.read<TeacherBloc>().state;
              final teachers =
                  state is TeacherLoaded ? state.teachers : const <Teacher>[];
              exportCsvWithFeedback(
                context,
                filename: exportCsvFilename('teachers'),
                content: teachersToCsv(teachers),
                rowCount: teachers.length,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: () {
              context.read<TeacherBloc>().add(LoadTeachers());
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final bloc = context.read<TeacherBloc>();
          await context.pushNamed(RouteNames.teacherOnboarding);
          if (!mounted) return;
          bloc.add(LoadTeachers());
        },
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('New Staff / نیا استاد'),
      ),
      body: BlocBuilder<TeacherBloc, TeacherState>(
        builder: (context, state) {
          if (state is TeacherLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is TeacherError) {
            return AppErrorWidget(
              message: state.message,
              onRetry: () {
                context.read<TeacherBloc>().add(LoadTeachers());
              },
            );
          }

          if (state is TeacherLoaded) {
            final allTeachers = state.teachers;
            final totalCount = allTeachers.length;

            bool isHifz(Teacher t) {
              final dept = t.department.toLowerCase().trim();
              final desig = t.designation.toLowerCase().trim();
              return dept.contains('hifz') ||
                  desig.contains('hifz') ||
                  dept.contains('حفظ') ||
                  desig.contains('حفظ');
            }

            bool isAdmin(Teacher t) {
              final dept = t.department.toLowerCase().trim();
              final desig = t.designation.toLowerCase().trim();
              return dept.contains('admin') ||
                  desig.contains('admin') ||
                  dept.contains('انتظام');
            }

            final hifzCount = allTeachers.where(isHifz).length;
            final adminCount = allTeachers.where(isAdmin).length;
            final activeCount = allTeachers
                .where((t) => t.status.toLowerCase().trim() == 'active')
                .length;

            final filteredTeachers = allTeachers.where((t) {
              if (_selectedCategory == 'HIFZ') {
                return isHifz(t);
              } else if (_selectedCategory == 'ACADEMIC') {
                return !isHifz(t) && !isAdmin(t);
              } else if (_selectedCategory == 'ADMIN') {
                return isAdmin(t);
              } else if (_selectedCategory == 'ACTIVE') {
                return t.status.toLowerCase().trim() == 'active';
              } else if (_selectedCategory == 'INACTIVE') {
                return t.status.toLowerCase().trim() != 'active';
              }
              return true;
            }).toList();

            return RefreshIndicator(
              onRefresh: () async {
                context.read<TeacherBloc>().add(LoadTeachers());
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Professional Portal Hero Header
                    const PortalHeroHeader(
                      title: 'Faculty & Staff Portal',
                      subtitle:
                          'Teachers Roster, Academic Assignments & Administration',
                      roleBadge: 'PORTAL / اساتذہ و عملہ',
                      icon: Icons.badge_rounded,
                    ),
                    const SizedBox(height: 20),

                    // 2. Statistics Bar
                    _buildFacultyStats(context, theme, totalCount, activeCount,
                        hifzCount, totalCount - hifzCount),
                    const SizedBox(height: 20),

                    // 3. 6-Tile Shortcut Grid
                    Text(
                      'Faculty Categorization & Actions / اساتذہ کے شعبہ جات',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    PortalShortcutGrid(
                      items: [
                        ShortcutItem(
                          label: 'All Faculty',
                          urduLabel: 'تمام اساتذہ و عملہ',
                          icon: Icons.people_alt_rounded,
                          color: _selectedCategory == 'ALL'
                              ? AppColors.primary
                              : Colors.teal.shade700,
                          badgeText: '$totalCount',
                          onTap: () {
                            if (_selectedCategory != 'ALL' &&
                                Navigator.of(context).canPop()) {
                              context.pop();
                            } else {
                              _selectCategory('ALL');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Hifz Asatizah',
                          urduLabel: 'اساتذہ حفظ',
                          icon: Icons.auto_stories_rounded,
                          color: _selectedCategory == 'HIFZ'
                              ? AppColors.accent
                              : const Color(0xFFD4AF37),
                          badgeText: '$hifzCount',
                          onTap: () {
                            if (_selectedCategory == 'ALL') {
                              context.pushNamed(RouteNames.teachersList,
                                  queryParameters: {'category': 'HIFZ'});
                            } else {
                              _selectCategory('HIFZ');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Academic Staff',
                          urduLabel: 'تدریسی اساتذہ',
                          icon: Icons.menu_book_rounded,
                          color: _selectedCategory == 'ACADEMIC'
                              ? Colors.indigo
                              : Colors.indigo.shade600,
                          onTap: () {
                            if (_selectedCategory == 'ALL') {
                              context.pushNamed(RouteNames.teachersList,
                                  queryParameters: {'category': 'ACADEMIC'});
                            } else {
                              _selectCategory('ACADEMIC');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Admin Staff',
                          urduLabel: 'انتظامی عملہ',
                          icon: Icons.admin_panel_settings_rounded,
                          color: _selectedCategory == 'ADMIN'
                              ? Colors.purple
                              : Colors.purple.shade700,
                          badgeText: '$adminCount',
                          onTap: () {
                            if (_selectedCategory == 'ALL') {
                              context.pushNamed(RouteNames.teachersList,
                                  queryParameters: {'category': 'ADMIN'});
                            } else {
                              _selectCategory('ADMIN');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Active Roster',
                          urduLabel: 'حاضر اساتذہ',
                          icon: Icons.check_circle_rounded,
                          color: _selectedCategory == 'ACTIVE'
                              ? Colors.green.shade800
                              : Colors.green.shade600,
                          badgeText: '$activeCount',
                          onTap: () {
                            if (_selectedCategory == 'ALL') {
                              context.pushNamed(RouteNames.teachersList,
                                  queryParameters: {'category': 'ACTIVE'});
                            } else {
                              _selectCategory('ACTIVE');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'New Onboarding',
                          urduLabel: 'نیا اندراج',
                          icon: Icons.person_add_alt_1_rounded,
                          color: AppColors.primary,
                          onTap: () async {
                            final bloc = context.read<TeacherBloc>();
                            await context
                                .pushNamed(RouteNames.teacherOnboarding);
                            if (!mounted) return;
                            bloc.add(LoadTeachers());
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // 4. Search & Directory Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Staff Directory / اساتذہ فہرست',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (_selectedCategory != 'ALL' ||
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

                    // Search Field
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search by name, ID, or department...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  context
                                      .read<TeacherBloc>()
                                      .add(const SearchTeachersEvent(''));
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
                        context
                            .read<TeacherBloc>()
                            .add(SearchTeachersEvent(query));
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 12),

                    // Active Filter Indicator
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
                            'Section: $_selectedCategory',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: theme.primaryColor),
                          ),
                          Text(
                            'Found: ${filteredTeachers.length} Members',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 5. Responsive List / Grid Layout
                    if (filteredTeachers.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.badge_outlined,
                                  size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              const Text(
                                  'No faculty members found for current section.'),
                              const SizedBox(height: 8),
                              TextButton(
                                  onPressed: _clearFilters,
                                  child: const Text('Show All Members')),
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
                          childAspectRatio: isDesktop ? 2.4 : 2.1,
                        ),
                        itemCount: filteredTeachers.length,
                        itemBuilder: (context, index) {
                          final teacher = filteredTeachers[index];
                          return TeacherCardWidget(
                            teacher: teacher,
                            onTap: () {
                              context.pushNamed(
                                RouteNames.teacherProfile,
                                pathParameters: {'id': teacher.id},
                                extra: teacher,
                              );
                            },
                          );
                        },
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredTeachers.length,
                        itemBuilder: (context, index) {
                          final teacher = filteredTeachers[index];
                          return TeacherCardWidget(
                            teacher: teacher,
                            onTap: () {
                              context.pushNamed(
                                RouteNames.teacherProfile,
                                pathParameters: {'id': teacher.id},
                                extra: teacher,
                              );
                            },
                          );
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

  Widget _buildFacultyStats(
    BuildContext context,
    ThemeData theme,
    int total,
    int active,
    int hifz,
    int academic,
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
          _buildStatItem('Total Faculty', '$total', theme.primaryColor),
          _buildStatDivider(),
          _buildStatItem('Active Staff', '$active', Colors.green.shade700),
          _buildStatDivider(),
          _buildStatItem('Hifz Asatizah', '$hifz', const Color(0xFFB8860B)),
          _buildStatDivider(),
          _buildStatItem('Academic/Admin', '$academic', Colors.teal.shade800),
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
