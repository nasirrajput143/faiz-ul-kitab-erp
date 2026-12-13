import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/repositories/attendance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/repositories/attendance_repository.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_bloc.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_event.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_state.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/widgets/attendance_tile_widget.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/structure_management/data/datasources/structure_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/structure_management/presentation/widgets/class_section_picker.dart';

class MarkAttendancePage extends StatelessWidget {
  final String? initialFilter;
  final AttendanceRepository? repository;

  const MarkAttendancePage({
    super.key,
    this.initialFilter,
    this.repository,
  });

  @override
  Widget build(BuildContext context) {
    final repo = repository ??
        AttendanceRepositoryImpl(
          localDataSource: AttendanceLocalDataSourceImpl(),
          remoteDataSource: AttendanceRemoteDataSourceImpl(),
        );

    return BlocProvider(
      create: (context) => AttendanceBloc(repository: repo)
        ..add(LoadDailyRoster(
          DateTime.now(),
          type: 'student',
        )),
      child: MarkAttendanceView(initialFilter: initialFilter),
    );
  }
}

class MarkAttendanceView extends StatefulWidget {
  final String? initialFilter;

  const MarkAttendanceView({super.key, this.initialFilter});

  @override
  State<MarkAttendanceView> createState() => _MarkAttendanceViewState();
}

class _MarkAttendanceViewState extends State<MarkAttendanceView> {
  final TextEditingController _searchController = TextEditingController();
  late String _statusFilter;
  String _selectedDepartment = 'ALL';
  String _selectedType = 'student'; // 'student' or 'staff'
  DateTime _selectedDate = DateTime.now();

  // Phase 6a class/section roster filter (students only). The picker
  // hides itself until structure is set up, and the links map stays
  // empty then, so the roster behaves exactly as before.
  String? _filterClassId;
  String? _filterSectionId;
  Map<String, ({String? classId, String? sectionId})> _studentClassLinks =
      const {};

  final List<String> _departments = const [
    'ALL',
    'Hifz Department',
    'Tajweed & Qiraat',
    'Dars-e-Nizami',
    'Primary Education',
  ];

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.initialFilter ?? 'all';
    _loadStudentClassLinks();
  }

  Future<void> _loadStudentClassLinks() async {
    try {
      final links =
          await StructureRemoteDataSourceImpl().getStudentClassLinks();
      if (mounted) setState(() => _studentClassLinks = links);
    } catch (_) {
      // Phase 6a SQL not run yet: no class filter, roster unchanged.
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    context.read<AttendanceBloc>().add(
          FilterRosterEvent(
            searchQuery: query,
            department: _selectedDepartment,
            statusFilter: _statusFilter,
          ),
        );
  }

  void _onDepartmentChanged(String? dept) {
    if (dept == null) return;
    setState(() {
      _selectedDepartment = dept;
    });
    context.read<AttendanceBloc>().add(
          LoadDailyRoster(
            _selectedDate,
            type: _selectedType,
            department: dept,
          ),
        );
  }

  void _onTypeChanged(String type) {
    if (_selectedType == type) return;
    setState(() {
      _selectedType = type;
    });
    context.read<AttendanceBloc>().add(
          LoadDailyRoster(
            _selectedDate,
            type: type,
            department: _selectedDepartment,
          ),
        );
  }

  void _onStatusFilterSelected(String status) {
    setState(() {
      _statusFilter = status;
    });
    context.read<AttendanceBloc>().add(
          FilterRosterEvent(
            searchQuery: _searchController.text,
            department: _selectedDepartment,
            statusFilter: status,
          ),
        );
  }

  Future<void> _pickDate(BuildContext ctx) async {
    final bloc = ctx.read<AttendanceBloc>();
    final picked = await showDatePicker(
      context: ctx,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (!mounted) return;
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      bloc.add(
        LoadDailyRoster(
          picked,
          type: _selectedType,
          department: _selectedDepartment,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final title = _selectedType == 'staff'
        ? 'Mark Staff Attendance / اساتذہ حاضری'
        : widget.initialFilter == 'present'
            ? 'Present Students Roster / حاضر طلبہ'
            : widget.initialFilter == 'absent'
                ? 'Absent Students Roster / غیر حاضر طلبہ'
                : widget.initialFilter == 'leave'
                    ? 'On-Leave Students / رخصت پر طلبہ'
                    : 'Mark Daily Attendance / حاضری اندراج';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Select Date / تاریخ تبدیل کریں',
            icon: const Icon(Icons.calendar_month_rounded),
            onPressed: () => _pickDate(context),
          ),
          IconButton(
            tooltip: 'Refresh / تازہ کاری',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              context.read<AttendanceBloc>().add(
                    LoadDailyRoster(
                      _selectedDate,
                      type: _selectedType,
                      department: _selectedDepartment,
                    ),
                  );
            },
          ),
        ],
      ),
      body: BlocListener<AttendanceBloc, AttendanceState>(
        listener: (context, state) {
          if (state is AttendanceSubmitSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.check_circle_outline, color: Colors.white),
                    const SizedBox(width: 8),
                    Expanded(child: Text(state.message)),
                  ],
                ),
                backgroundColor: Colors.green.shade700,
                behavior: SnackBarBehavior.floating,
              ),
            );
          } else if (state is AttendanceError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.white),
                    const SizedBox(width: 8),
                    Expanded(child: Text(state.message)),
                  ],
                ),
                backgroundColor: Colors.red.shade700,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        },
        child: Column(
          children: [
            // Filter and Control Header Bar
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              color: theme.cardColor,
              child: Column(
                children: [
                  // Row 1: Student / Staff Toggle and Date Chip
                  Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'student',
                              label: Text('Students / طلبہ'),
                              icon: Icon(Icons.school_rounded, size: 16),
                            ),
                            ButtonSegment(
                              value: 'staff',
                              label: Text('Staff / اساتذہ'),
                              icon: Icon(Icons.badge_rounded, size: 16),
                            ),
                          ],
                          selected: {_selectedType},
                          onSelectionChanged: (set) =>
                              _onTypeChanged(set.first),
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        onTap: () => _pickDate(context),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            border: Border.all(color: theme.dividerColor),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.event_rounded,
                                  size: 16, color: AppColors.primary),
                              const SizedBox(width: 6),
                              Text(
                                '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Row 2: Search Input and Department Dropdown
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search name or roll #...',
                            prefixIcon:
                                const Icon(Icons.search_rounded, size: 20),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 18),
                                    onPressed: () {
                                      _searchController.clear();
                                      _onSearchChanged('');
                                    },
                                  )
                                : null,
                            contentPadding: const EdgeInsets.symmetric(
                                vertical: 8, horizontal: 12),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            isDense: true,
                          ),
                          onChanged: _onSearchChanged,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          value: _selectedDepartment,
                          isExpanded: true,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(
                                vertical: 8, horizontal: 10),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            isDense: true,
                          ),
                          items: _departments.map((dept) {
                            return DropdownMenuItem(
                              value: dept,
                              child: Text(
                                dept,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            );
                          }).toList(),
                          onChanged: _onDepartmentChanged,
                        ),
                      ),
                    ],
                  ),
                  // Phase 6a: class/section filter for the student
                  // roster (hidden until structure is set up).
                  if (_selectedType == 'student') ...[
                    const SizedBox(height: 10),
                    ClassSectionPicker(
                      noneLabel: 'All Classes / تمام کلاسز',
                      onChanged: (selection) {
                        setState(() {
                          _filterClassId = selection?.classId;
                          _filterSectionId = selection?.sectionId;
                        });
                      },
                    ),
                  ],
                  const SizedBox(height: 10),

                  // Row 3: Status Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip('All / تمام', 'all'),
                        const SizedBox(width: 6),
                        _buildFilterChip('Present / حاضر', 'present',
                            color: Colors.green.shade700),
                        const SizedBox(width: 6),
                        _buildFilterChip('Absent / غیر حاضر', 'absent',
                            color: Colors.red.shade700),
                        const SizedBox(width: 6),
                        _buildFilterChip('Late / تاخیر', 'late',
                            color: Colors.amber.shade800),
                        const SizedBox(width: 6),
                        _buildFilterChip('Leave / رخصت', 'leave',
                            color: Colors.blue.shade700),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Content Roster List
            Expanded(
              child: BlocBuilder<AttendanceBloc, AttendanceState>(
                builder: (context, state) {
                  if (state is AttendanceLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (state is AttendanceError) {
                    return AppErrorWidget(
                      message: state.message,
                      onRetry: () {
                        context.read<AttendanceBloc>().add(
                              LoadDailyRoster(
                                _selectedDate,
                                type: _selectedType,
                                department: _selectedDepartment,
                              ),
                            );
                      },
                    );
                  }

                  if (state is AttendanceRosterLoaded) {
                    var displayedRoster = state.displayedRoster;
                    // Phase 6a class/section filter (display only;
                    // saving still submits the loaded roster, same
                    // as the status filter).
                    if (_selectedType == 'student' && _filterClassId != null) {
                      displayedRoster = displayedRoster.where((record) {
                        final link = _studentClassLinks[record.personId];
                        if (link?.classId != _filterClassId) return false;
                        if (_filterSectionId != null &&
                            link?.sectionId != _filterSectionId) {
                          return false;
                        }
                        return true;
                      }).toList();
                    }
                    int countStatus(AttendanceStatus status) =>
                        displayedRoster.where((r) => r.status == status).length;

                    if (displayedRoster.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_off_rounded,
                                size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              'No matching persons found.',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(color: Colors.grey.shade600),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Try adjusting your search query, department or status filter.',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: [
                        // Roster Stats Bar
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16.0, vertical: 8.0),
                          color: theme.scaffoldBackgroundColor,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${displayedRoster.length} Listed / فہرست',
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              Row(
                                children: [
                                  _buildStatBadge(
                                      'P: ${countStatus(AttendanceStatus.present)}',
                                      Colors.green.shade700),
                                  const SizedBox(width: 6),
                                  _buildStatBadge(
                                      'A: ${countStatus(AttendanceStatus.absent)}',
                                      Colors.red.shade700),
                                  const SizedBox(width: 6),
                                  _buildStatBadge(
                                      'L: ${countStatus(AttendanceStatus.late)}',
                                      Colors.amber.shade800),
                                  const SizedBox(width: 6),
                                  _buildStatBadge(
                                      'Lv: ${countStatus(AttendanceStatus.leave)}',
                                      Colors.blue.shade700),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView.builder(
                            itemCount: displayedRoster.length,
                            itemBuilder: (context, index) {
                              final record = displayedRoster[index];
                              return AttendanceTileWidget(
                                record: record,
                                onStatusChanged: (newStatus) {
                                  context.read<AttendanceBloc>().add(
                                        ToggleAttendanceStatus(
                                          recordId: record.id,
                                          personId: record.personId,
                                          newStatus: newStatus,
                                        ),
                                      );
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  }

                  return const SizedBox.shrink();
                },
              ),
            ),

            // Persistent Save Action Bar
            BlocBuilder<AttendanceBloc, AttendanceState>(
              builder: (context, state) {
                final isSaving = state is AttendanceLoading;

                return Container(
                  padding: const EdgeInsets.all(16.0),
                  width: double.infinity,
                  color: theme.cardColor,
                  child: AppButton(
                    text: isSaving
                        ? 'Saving to Database...'
                        : 'Save Attendance Roster / محفوظ کریں',
                    icon: Icons.save_rounded,
                    isLoading: isSaving,
                    onPressed: isSaving
                        ? null
                        : () {
                            context
                                .read<AttendanceBloc>()
                                .add(SubmitAttendanceRoster());
                          },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, String value, {Color? color}) {
    final isSelected = _statusFilter == value;
    final activeColor = color ?? AppColors.primary;

    return FilterChip(
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 11,
        color: isSelected ? Colors.white : (color ?? Colors.black87),
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      selected: isSelected,
      selectedColor: activeColor,
      backgroundColor: Colors.grey.shade100,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      onSelected: (_) => _onStatusFilterSelected(value),
    );
  }

  Widget _buildStatBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style:
            TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
}
