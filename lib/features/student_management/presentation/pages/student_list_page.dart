import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/cache/offline_banner.dart';
import 'package:faiz_ul_kitab/core/cache/offline_cache.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/core/pagination/pagination.dart';
import 'package:faiz_ul_kitab/core/pagination/pagination_widgets.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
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
      ),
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

  // Phase 7: server-side pagination + offline read cache. The list is
  // fetched page by page (.range) directly from Supabase; search and
  // department/status/class filters are applied server-side too, so
  // search covers every student, not only the loaded pages.
  static const int _pageSize = kDefaultPageSize;
  final OfflineCache _cache = OfflineCache();
  List<Student> _students = const [];
  PageRequest _request = const PageRequest(pageSize: _pageSize);
  bool _hasMore = false;
  int? _totalMatching;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  DateTime? _offlineSavedAt;
  DateTime? _lastUpdatedAt;
  int? _totalCount;
  int? _activeCount;
  int? _hifzCount;
  Timer? _searchDebounce;
  int _fetchSeq = 0;

  bool get _isUnfiltered =>
      _searchController.text.trim().isEmpty &&
      _selectedDepartment == 'ALL' &&
      _statusFilter == 'ALL' &&
      _filterClassId == null &&
      _filterSectionId == null;

  @override
  void initState() {
    super.initState();
    _selectedDepartment = widget.initialDepartment ?? 'ALL';
    _statusFilter = widget.initialStatus ?? 'ALL';
    _loadFirstPage();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  bool _isStudentHifz(Student s) =>
      s.isHifzStudent ||
      s.gradeOrDepartment.toLowerCase().contains('hifz') ||
      s.gradeOrDepartment.contains('حفظ');

  /// Builds the filtered students query (search + department + status
  /// + class/section), all server-side.
  PostgrestFilterBuilder<List<Map<String, dynamic>>> _studentsQuery() {
    var query = resolveSupabaseClient(null).from('students').select();
    final term = sanitizeSearchTerm(_searchController.text);
    if (term.isNotEmpty) {
      query = query.or(orIlikeCondition(
        const ['full_name', 'roll_number', 'father_name', 'guardian_phone'],
        term,
      ));
    }
    switch (_selectedDepartment) {
      case 'HIFZ':
        query =
            query.or('is_hifz_student.eq.true,grade_or_department.ilike.%hifz%,'
                'grade_or_department.ilike.%حفظ%');
      case 'NAZRA':
        query = query.ilike('grade_or_department', '%nazra%');
      case 'DARS':
        query = query.ilike('grade_or_department', '%dars%');
      case 'TAJWEED':
        query = query.ilike('grade_or_department', '%tajweed%');
    }
    if (_statusFilter == 'ACTIVE') query = query.eq('is_active', true);
    if (_statusFilter == 'INACTIVE') query = query.eq('is_active', false);
    if (_filterClassId != null) query = query.eq('class_id', _filterClassId!);
    if (_filterSectionId != null) {
      query = query.eq('section_id', _filterSectionId!);
    }
    return query;
  }

  Future<PageResult<Student>> _fetchPage(PageRequest request,
      {required int alreadyLoaded}) async {
    final response = await _studentsQuery()
        .order('admission_date', ascending: false)
        .order('full_name', ascending: true)
        .range(request.from, request.to)
        .count(CountOption.exact);
    final students = (response.data as List)
        .map((item) =>
            StudentModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
    return PageResult<Student>(
      items: students,
      request: request,
      totalCount: response.count,
      loadedCount: alreadyLoaded + students.length,
    );
  }

  /// Headline counts via exact-count queries (no rows transferred).
  Future<void> _fetchStats() async {
    final client = resolveSupabaseClient(null);
    final total =
        await client.from('students').select('id').count(CountOption.exact);
    final active = await client
        .from('students')
        .select('id')
        .eq('is_active', true)
        .count(CountOption.exact);
    final hifz = await client
        .from('students')
        .select('id')
        .or('is_hifz_student.eq.true,grade_or_department.ilike.%hifz%,'
            'grade_or_department.ilike.%حفظ%')
        .count(CountOption.exact);
    _totalCount = total.count;
    _activeCount = active.count;
    _hifzCount = hifz.count;
  }

  Future<void> _loadFirstPage() async {
    final seq = ++_fetchSeq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      const request = PageRequest(pageSize: _pageSize);
      final result = await _fetchPage(request, alreadyLoaded: 0);
      await _fetchStats();
      if (!mounted || seq != _fetchSeq) return;
      setState(() {
        _students = result.items;
        _request = request;
        _hasMore = result.hasMore;
        _totalMatching = result.totalCount;
        _loading = false;
        _offlineSavedAt = null;
        _lastUpdatedAt = DateTime.now();
      });
      if (_isUnfiltered) {
        // Cache the first page for offline viewing (read-only copy).
        unawaited(_cache.save(OfflineCacheKeys.studentListFirstPage, {
          'students': [
            for (final s in result.items) StudentModel.fromStudent(s).toJson(),
          ],
          'totalMatching': result.totalCount,
          'totalCount': _totalCount,
          'activeCount': _activeCount,
          'hifzCount': _hifzCount,
        }));
      }
    } catch (e) {
      if (!mounted || seq != _fetchSeq) return;
      // Offline fallback: show the last saved first page (unfiltered
      // browse only, so cached rows match what the screen claims).
      if (_isUnfiltered) {
        final entry = await _cache.read(OfflineCacheKeys.studentListFirstPage);
        final payload = entry?.payload;
        if (entry != null && payload is Map && mounted && seq == _fetchSeq) {
          final cached = (payload['students'] as List? ?? const [])
              .map((item) =>
                  StudentModel.fromJson(Map<String, dynamic>.from(item as Map)))
              .toList();
          setState(() {
            _students = cached;
            _hasMore = false;
            _totalMatching =
                (payload['totalMatching'] as num?)?.toInt() ?? cached.length;
            _totalCount = (payload['totalCount'] as num?)?.toInt();
            _activeCount = (payload['activeCount'] as num?)?.toInt();
            _hifzCount = (payload['hifzCount'] as num?)?.toInt();
            _loading = false;
            _offlineSavedAt = entry.savedAt;
            _lastUpdatedAt = entry.savedAt;
          });
          return;
        }
      }
      if (!mounted || seq != _fetchSeq) return;
      setState(() {
        _loading = false;
        if (_students.isEmpty) {
          _error = friendlyErrorMessage(e, action: 'load students');
        }
      });
      if (_students.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'load students')),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _offlineSavedAt != null) return;
    final seq = _fetchSeq;
    setState(() => _loadingMore = true);
    try {
      final next = _request.next();
      final result = await _fetchPage(next, alreadyLoaded: _students.length);
      if (!mounted || seq != _fetchSeq) return;
      setState(() {
        _students = [..._students, ...result.items];
        _request = next;
        _hasMore = result.hasMore;
        _totalMatching = result.totalCount ?? _totalMatching;
        _loadingMore = false;
        _lastUpdatedAt = DateTime.now();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(friendlyErrorMessage(e, action: 'load more students')),
        backgroundColor: Colors.red,
      ));
    }
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedDepartment = 'ALL';
      _statusFilter = 'ALL';
      _filterClassId = null;
      _filterSectionId = null;
      _classPickerReset++;
    });
    _loadFirstPage();
  }

  void _selectCategory(String dept, {String status = 'ALL'}) {
    setState(() {
      _selectedDepartment = dept;
      _statusFilter = status;
    });
    _loadFirstPage();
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
            tooltip: 'Export loaded students (CSV) / '
                'دکھائے گئے طلباء برآمد کریں',
            onPressed: () {
              final students = _students;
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
            onPressed: _loadFirstPage,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.pushNamed(RouteNames.studentAdmission);
          if (mounted) _loadFirstPage();
        },
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('New Admission / نیا داخلہ'),
      ),
      body: Builder(
        builder: (context) {
          if (_loading && _students.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_error != null && _students.isEmpty) {
            return AppErrorWidget(
              message: _error!,
              onRetry: _loadFirstPage,
            );
          }
          {
            final totalCount = _totalCount ?? _students.length;
            final activeCount =
                _activeCount ?? _students.where((s) => s.isActive).length;
            final hifzCount =
                _hifzCount ?? _students.where(_isStudentHifz).length;
            final academicCount = totalCount - hifzCount;
            // Search/filters already applied server-side; _students is
            // the loaded pages of the matching set.
            final filteredStudents = _students;

            return RefreshIndicator(
              onRefresh: _loadFirstPage,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_offlineSavedAt != null)
                      OfflineBanner(
                        savedAt: _offlineSavedAt,
                        onRetry: _loadFirstPage,
                      )
                    else if (_lastUpdatedAt != null) ...[
                      LastUpdatedLabel(savedAt: _lastUpdatedAt!),
                      const SizedBox(height: 8),
                    ],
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
                            await context
                                .pushNamed(RouteNames.studentAdmission);
                            if (mounted) _loadFirstPage();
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
                        _loadFirstPage();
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
                                  setState(() {});
                                  _loadFirstPage();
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
                        _searchDebounce?.cancel();
                        _searchDebounce = Timer(
                          const Duration(milliseconds: 400),
                          _loadFirstPage,
                        );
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
                            'Found: ${_totalMatching ?? filteredStudents.length} Students',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'تلاش تمام طلباء میں ہوتی ہے؛ فہرست $_pageSize، $_pageSize '
                      'کر کے لوڈ ہوتی ہے۔ Search covers all students; '
                      'the list loads $_pageSize at a time.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: Colors.grey.shade600),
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
                              await context.pushNamed(
                                RouteNames.studentProfile,
                                pathParameters: {'id': student.id},
                                extra: student,
                              );
                              if (mounted) _loadFirstPage();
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
                              await context.pushNamed(
                                RouteNames.studentProfile,
                                pathParameters: {'id': student.id},
                                extra: student,
                              );
                              if (mounted) _loadFirstPage();
                            },
                          );
                        },
                      ),
                    if (filteredStudents.isNotEmpty)
                      LoadMoreFooter(
                        hasMore: _hasMore && _offlineSavedAt == null,
                        isLoadingMore: _loadingMore,
                        loadedCount: filteredStudents.length,
                        totalCount: _totalMatching,
                        onLoadMore: _loadMore,
                      ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            );
          }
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
