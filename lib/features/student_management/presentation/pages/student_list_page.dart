import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/export/csv_export.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/export/id_cert_actions.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_local_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/repositories/student_repository_impl.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/repositories/student_repository.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_bloc.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_event.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/bloc/student_state.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/widgets/student_card_widget.dart';
import 'package:faiz_ul_kitab/features/structure_management/presentation/widgets/class_section_picker.dart';

import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';

class StudentListPage extends StatelessWidget {
  final String? initialDepartment;
  final String? initialStatus;

  /// Optional repository override, used by tests. Defaults to the real
  /// Supabase-backed repository.
  final StudentRepository? repository;

  const StudentListPage(
      {super.key, this.initialDepartment, this.initialStatus, this.repository});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => StudentBloc(
        repository: repository ??
            StudentRepositoryImpl(
              localDataSource: StudentLocalDataSourceImpl(),
              remoteDataSource: StudentRemoteDataSourceImpl(),
            ),
      )..add(LoadStudents()),
      child: StudentListView(
          initialDepartment: initialDepartment, initialStatus: initialStatus),
    );
  }
}

class StudentListView extends StatefulWidget {
  final String? initialDepartment;
  final String? initialStatus;

  const StudentListView(
      {super.key, this.initialDepartment, this.initialStatus});

  @override
  State<StudentListView> createState() => _StudentListViewState();
}

class _StudentListViewState extends State<StudentListView> {
  final TextEditingController _searchController = TextEditingController();
  late String _selectedDepartment;
  late String _statusFilter;

  // Phase 6a class/section filter (null = all). The picker hides
  // itself when structure is not set up yet, so this stays inert.
  String? _filterClassId;
  String? _filterSectionId;
  int _classPickerReset = 0;

  @override
  void initState() {
    super.initState();
    _selectedDepartment = widget.initialDepartment ?? 'ALL';
    _statusFilter = widget.initialStatus ?? 'ALL';
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isStudentHifz(Student s) =>
      s.isHifzStudent ||
      s.gradeOrDepartment.toLowerCase().contains('hifz') ||
      s.gradeOrDepartment.contains('حفظ');

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedDepartment = 'ALL';
      _statusFilter = 'ALL';
      _filterClassId = null;
      _filterSectionId = null;
      _classPickerReset++;
    });
    context.read<StudentBloc>().add(const SearchStudents(''));
  }

  void _selectCategory(String dept, {String status = 'ALL'}) {
    setState(() {
      _selectedDepartment = dept;
      _statusFilter = status;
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
          _selectedDepartment == 'HIFZ'
              ? 'Hifz Department / شعبہ حفظ'
              : _selectedDepartment == 'NAZRA'
                  ? 'Nazra Department / شعبہ ناظرہ'
                  : _selectedDepartment == 'DARS'
                      ? 'Dars-e-Nizami / درسِ نظامی'
                      : _selectedDepartment == 'TAJWEED'
                          ? 'Tajweed & Qiraat / تجوید و قرات'
                          : _statusFilter == 'ACTIVE'
                              ? 'Active Students / فعال طلباء'
                              : _statusFilter == 'INACTIVE'
                                  ? 'Inactive Students / غیر فعال طلباء'
                                  : 'Student Management / طلبہ ڈائریکٹری',
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.badge_rounded),
            tooltip: 'ID Cards & Certificates / کارڈ و اسناد',
            onSelected: (value) {
              if (value == 'id_cards') {
                showBulkStudentIdCardsDialog(context);
              } else if (value == 'certificates') {
                showCertificateDialog(context);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'id_cards',
                child: Text('ID Cards (by class) / شناختی کارڈ'),
              ),
              PopupMenuItem(
                value: 'certificates',
                child: Text('Certificates / اسناد'),
              ),
            ],
          ),
          CsvExportButton(
            tooltip: 'Export students (CSV)',
            onPressed: () {
              final state = context.read<StudentBloc>().state;
              final students =
                  state is StudentLoaded ? state.students : const <Student>[];
              exportCsvWithFeedback(
                context,
                filename: exportCsvFilename('students'),
                content: studentsToCsv(students),
                rowCount: students.length,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: () {
              context.read<StudentBloc>().add(LoadStudents());
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final bloc = context.read<StudentBloc>();
          await context.pushNamed(RouteNames.studentAdmission);
          bloc.add(LoadStudents());
        },
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('New Admission / نیا داخلہ'),
      ),
      body: BlocBuilder<StudentBloc, StudentState>(
        builder: (context, state) {
          if (state is StudentLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is StudentError) {
            return AppErrorWidget(
              message: state.message,
              onRetry: () {
                context.read<StudentBloc>().add(LoadStudents());
              },
            );
          }

          if (state is StudentLoaded) {
            final allStudents = state.students;
            final totalCount = allStudents.length;
            final activeCount = allStudents.where((s) => s.isActive).length;
            final hifzCount = allStudents.where(_isStudentHifz).length;
            final academicCount = totalCount - hifzCount;

            final filteredStudents = state.filteredStudents.where((s) {
              // Department Filter
              if (_selectedDepartment != 'ALL') {
                if (_selectedDepartment == 'HIFZ' && !_isStudentHifz(s))
                  return false;
                if (_selectedDepartment == 'NAZRA' &&
                    !s.gradeOrDepartment.toLowerCase().contains('nazra'))
                  return false;
                if (_selectedDepartment == 'DARS' &&
                    !s.gradeOrDepartment.toLowerCase().contains('dars'))
                  return false;
                if (_selectedDepartment == 'TAJWEED' &&
                    !s.gradeOrDepartment.toLowerCase().contains('tajweed'))
                  return false;
              }

              // Status Filter
              if (_statusFilter == 'ACTIVE' && !s.isActive) return false;
              if (_statusFilter == 'INACTIVE' && s.isActive) return false;

              // Phase 6a class/section filter
              if (_filterClassId != null && s.classId != _filterClassId) {
                return false;
              }
              if (_filterSectionId != null && s.sectionId != _filterSectionId) {
                return false;
              }

              return true;
            }).toList();

            return RefreshIndicator(
              onRefresh: () async {
                context.read<StudentBloc>().add(LoadStudents());
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Professional Portal Hero Header
                    const PortalHeroHeader(
                      title: 'Student Management Portal',
                      subtitle:
                          'Comprehensive Student Registry & Academic Records',
                      roleBadge: 'PORTAL / طلبہ انتظامیہ',
                      icon: Icons.school_rounded,
                    ),
                    const SizedBox(height: 20),

                    // 2. Quick Statistics Bar
                    _buildDirectoryStats(context, theme, totalCount,
                        activeCount, hifzCount, academicCount),
                    const SizedBox(height: 20),

                    // 3. 8-Tile Category & Action Shortcuts Matrix
                    Text(
                      'Department & Management Sections / انتظامی شعبہ جات',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    PortalShortcutGrid(
                      items: [
                        ShortcutItem(
                          label: 'All Students',
                          urduLabel: 'تمام طلباء',
                          icon: Icons.people_alt_rounded,
                          color: _selectedDepartment == 'ALL' &&
                                  _statusFilter == 'ALL'
                              ? AppColors.primary
                              : Colors.teal.shade700,
                          badgeText: '$totalCount',
                          onTap: () {
                            if ((_selectedDepartment != 'ALL' ||
                                    _statusFilter != 'ALL') &&
                                Navigator.of(context).canPop()) {
                              context.pop();
                            } else {
                              _selectCategory('ALL', status: 'ALL');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Hifz Dept',
                          urduLabel: 'شعبہ حفظ',
                          icon: Icons.auto_stories_rounded,
                          color: _selectedDepartment == 'HIFZ'
                              ? AppColors.accent
                              : const Color(0xFFD4AF37),
                          badgeText: '$hifzCount',
                          onTap: () {
                            if (_selectedDepartment == 'ALL') {
                              context.pushNamed(RouteNames.studentsList,
                                  queryParameters: {'department': 'HIFZ'});
                            } else {
                              _selectCategory('HIFZ');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Nazra Dept',
                          urduLabel: 'شعبہ ناظرہ',
                          icon: Icons.menu_book_rounded,
                          color: _selectedDepartment == 'NAZRA'
                              ? Colors.indigo
                              : Colors.indigo.shade600,
                          onTap: () {
                            if (_selectedDepartment == 'ALL') {
                              context.pushNamed(RouteNames.studentsList,
                                  queryParameters: {'department': 'NAZRA'});
                            } else {
                              _selectCategory('NAZRA');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Dars-e-Nizami',
                          urduLabel: 'درسِ نظامی',
                          icon: Icons.import_contacts_rounded,
                          color: _selectedDepartment == 'DARS'
                              ? Colors.purple
                              : Colors.purple.shade700,
                          onTap: () {
                            if (_selectedDepartment == 'ALL') {
                              context.pushNamed(RouteNames.studentsList,
                                  queryParameters: {'department': 'DARS'});
                            } else {
                              _selectCategory('DARS');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Tajweed',
                          urduLabel: 'تجوید و قرات',
                          icon: Icons.record_voice_over_rounded,
                          color: _selectedDepartment == 'TAJWEED'
                              ? Colors.blue
                              : Colors.blue.shade700,
                          onTap: () {
                            if (_selectedDepartment == 'ALL') {
                              context.pushNamed(RouteNames.studentsList,
                                  queryParameters: {'department': 'TAJWEED'});
                            } else {
                              _selectCategory('TAJWEED');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Active Students',
                          urduLabel: 'فعال طلباء',
                          icon: Icons.check_circle_rounded,
                          color: _statusFilter == 'ACTIVE'
                              ? Colors.green.shade800
                              : Colors.green.shade600,
                          badgeText: '$activeCount',
                          onTap: () {
                            if (_statusFilter == 'ALL') {
                              context.pushNamed(RouteNames.studentsList,
                                  queryParameters: {'status': 'ACTIVE'});
                            } else {
                              _selectCategory('ALL', status: 'ACTIVE');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Inactive',
                          urduLabel: 'غیر فعال',
                          icon: Icons.pause_circle_rounded,
                          color: _statusFilter == 'INACTIVE'
                              ? Colors.red.shade800
                              : Colors.red.shade600,
                          badgeText: '${totalCount - activeCount}',
                          onTap: () {
                            if (_statusFilter == 'ALL') {
                              context.pushNamed(RouteNames.studentsList,
                                  queryParameters: {'status': 'INACTIVE'});
                            } else {
                              _selectCategory('ALL', status: 'INACTIVE');
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'New Admission',
                          urduLabel: 'نیا داخلہ',
                          icon: Icons.person_add_alt_1_rounded,
                          color: AppColors.primary,
                          onTap: () async {
                            final bloc = context.read<StudentBloc>();
                            await context
                                .pushNamed(RouteNames.studentAdmission);
                            bloc.add(LoadStudents());
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // 4. Search & Filter Bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Student Directory List / طلباء فہرست',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (_selectedDepartment != 'ALL' ||
                            _statusFilter != 'ALL' ||
                            _filterClassId != null ||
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

                    // Phase 6a: class/section filter (hidden until
                    // structure is set up).
                    ClassSectionPicker(
                      key: ValueKey(_classPickerReset),
                      noneLabel: 'All Classes / تمام کلاسز',
                      onChanged: (selection) {
                        setState(() {
                          _filterClassId = selection?.classId;
                          _filterSectionId = selection?.sectionId;
                        });
                      },
                    ),
                    const SizedBox(height: 12),

                    // Multi-Attribute Search Field
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText:
                            'Search by name, roll #, father name, or phone...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  context
                                      .read<StudentBloc>()
                                      .add(const SearchStudents(''));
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
                        context.read<StudentBloc>().add(SearchStudents(query));
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 12),

                    // Current Active Filter Tag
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
                            'Active Filter: $_selectedDepartment • Status: $_statusFilter',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: theme.primaryColor),
                          ),
                          Text(
                            'Found: ${filteredStudents.length} Students',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 5. Responsive List / Grid Layout
                    if (filteredStudents.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.person_search_rounded,
                                  size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              const Text(
                                  'No students found for current section.'),
                              const SizedBox(height: 8),
                              TextButton(
                                  onPressed: _clearFilters,
                                  child: const Text('Show All Students')),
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
                        itemCount: filteredStudents.length,
                        itemBuilder: (context, index) {
                          final student = filteredStudents[index];
                          return StudentCardWidget(
                            student: student,
                            onTap: () async {
                              final bloc = context.read<StudentBloc>();
                              await context.pushNamed(
                                RouteNames.studentProfile,
                                pathParameters: {'id': student.id},
                                extra: student,
                              );
                              if (context.mounted) {
                                bloc.add(LoadStudents());
                              }
                            },
                          );
                        },
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredStudents.length,
                        itemBuilder: (context, index) {
                          final student = filteredStudents[index];
                          return StudentCardWidget(
                            student: student,
                            onTap: () async {
                              final bloc = context.read<StudentBloc>();
                              await context.pushNamed(
                                RouteNames.studentProfile,
                                pathParameters: {'id': student.id},
                                extra: student,
                              );
                              if (context.mounted) {
                                bloc.add(LoadStudents());
                              }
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

  Widget _buildDirectoryStats(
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
          _buildStatItem('Total Students', '$total', theme.primaryColor),
          _buildStatDivider(),
          _buildStatItem('Active Roster', '$active', Colors.green.shade700),
          _buildStatDivider(),
          _buildStatItem('Hifz Dept', '$hifz', const Color(0xFFB8860B)),
          _buildStatDivider(),
          _buildStatItem('Academic', '$academic', Colors.teal.shade800),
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
