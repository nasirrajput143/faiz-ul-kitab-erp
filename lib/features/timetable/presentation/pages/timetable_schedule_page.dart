import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/confirm_delete_dialog.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/timetable/data/datasources/timetable_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';

class TimetableSchedulePage extends StatefulWidget {
  final String? departmentOverride;
  final String? teacherOverride;

  const TimetableSchedulePage({
    super.key,
    this.departmentOverride,
    this.teacherOverride,
  });

  @override
  State<TimetableSchedulePage> createState() => _TimetableSchedulePageState();
}

class _TimetableSchedulePageState extends State<TimetableSchedulePage> {
  final TimetableRemoteDataSource _timetableDataSource =
      TimetableRemoteDataSourceImpl();
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();
  final TeacherRemoteDataSource _teacherDataSource =
      TeacherRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  List<TimetableModel> _entries = [];
  String _activeDay = 'Monday';
  String _scheduleTitle = 'Class Schedule / شیڈول';
  bool _canDelete = false;

  final List<String> _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Saturday',
    'Sunday'
  ];

  @override
  void initState() {
    super.initState();
    _loadTimetable();
  }

  Future<void> _loadTimetable() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authState = context.read<AuthBloc>().state;
      String email = '';
      if (authState is AuthenticatedState) {
        email = authState.user.email;
        // Delete is admin/principal only (matches the RLS delete policy).
        _canDelete = authState.user.role.name == 'admin' ||
            authState.user.role.name == 'principal';
      }

      List<TimetableModel> list = [];

      if (widget.departmentOverride != null) {
        _scheduleTitle = widget.departmentOverride!;
        list = await _timetableDataSource
            .getTimetableForDepartment(widget.departmentOverride!);
      } else if (widget.teacherOverride != null) {
        _scheduleTitle = 'Ustad Schedule (${widget.teacherOverride})';
        list = await _timetableDataSource
            .getTimetableForTeacher(widget.teacherOverride!);
      } else {
        // Dynamic Role-based auto resolution
        final teacher = await _teacherDataSource.getTeacherByEmail(email);
        if (teacher != null) {
          _scheduleTitle = 'Ustad Schedule (${teacher.name})';
          list =
              await _timetableDataSource.getTimetableForTeacher(teacher.name);
        } else {
          final student = await _studentDataSource.getStudentByEmail(email);
          if (student != null) {
            _scheduleTitle = '${student.gradeOrDepartment} Class Schedule';
            list = await _timetableDataSource
                .getTimetableForDepartment(student.gradeOrDepartment);
          } else {
            _scheduleTitle = 'General Madrasa Schedule';
            list = await _timetableDataSource
                .getTimetableForDepartment('Hifz-ul-Quran');
          }
        }
      }

      if (mounted) {
        setState(() {
          _entries = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteEntry(TimetableModel entry) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete Timetable Entry?',
      message:
          '${entry.periodName} (${entry.subject}, ${entry.dayOfWeek}) will be permanently deleted.',
    );
    if (!confirmed || !mounted) return;
    try {
      await _timetableDataSource.deleteTimetableEntry(entry.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timetable entry deleted.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadTimetable();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dayEntries = _entries
        .where((e) => e.dayOfWeek.toLowerCase() == _activeDay.toLowerCase())
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Timetable & Schedule / نظام الاوقات'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadTimetable,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(message: _errorMessage!, onRetry: _loadTimetable)
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PortalHeroHeader(
                        title: _scheduleTitle,
                        subtitle: 'Academic & Madrasa Timings',
                        roleBadge: 'SCHEDULE / اوقات کار',
                        icon: Icons.schedule_rounded,
                      ),
                      const SizedBox(height: 20),

                      // 4-Tile Shortcut Grid
                      Text(
                        'Timetable Sections & Portals / شیڈول روابط',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      PortalShortcutGrid(
                        items: [
                          ShortcutItem(
                            label: 'Today\'s Classes',
                            urduLabel: 'آج کی کلاسز',
                            icon: Icons.access_time_filled_rounded,
                            color: AppColors.primary,
                            badgeText: '${dayEntries.length}',
                            onTap: () {},
                          ),
                          ShortcutItem(
                            label: 'Full Week Schedule',
                            urduLabel: 'مکمل ہفتہ شیڈول',
                            icon: Icons.calendar_month_rounded,
                            color: AppColors.accent,
                            badgeText: '${_entries.length}',
                            onTap: () {},
                          ),
                          ShortcutItem(
                            label: 'Student Diary',
                            urduLabel: 'طلباء ڈائری',
                            icon: Icons.book_rounded,
                            color: Colors.indigo.shade600,
                            onTap: () =>
                                context.pushNamed(RouteNames.studentDiary),
                          ),
                          ShortcutItem(
                            label: 'Faculty Directory',
                            urduLabel: 'اساتذہ ڈائریکٹری',
                            icon: Icons.badge_rounded,
                            color: Colors.teal.shade700,
                            onTap: () =>
                                context.pushNamed(RouteNames.teachersList),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      Text(
                        'Select Day / دن منتخب کریں',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Day Selector
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _weekdays.map((day) {
                            final isSelected = day == _activeDay;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: ChoiceChip(
                                label: Text(day),
                                selected: isSelected,
                                onSelected: (_) =>
                                    setState(() => _activeDay = day),
                                selectedColor: AppColors.primary,
                                labelStyle: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : theme.textTheme.bodyMedium?.color,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 20),

                      if (dayEntries.isEmpty)
                        _buildEmptyDayState(context)
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: dayEntries.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final item = dayEntries[index];
                            return Card(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16)),
                              elevation: 1.5,
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color:
                                            AppColors.primary.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const Icon(
                                          Icons.access_time_filled_rounded,
                                          color: AppColors.primary,
                                          size: 24),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                item.periodName,
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16),
                                              ),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: AppColors.accent
                                                      .withOpacity(0.2),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  item.roomNumber,
                                                  style: const TextStyle(
                                                      color:
                                                          AppColors.primaryDark,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 11),
                                                ),
                                              ),
                                              if (_canDelete)
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons
                                                        .delete_outline_rounded,
                                                    color: Colors.red,
                                                  ),
                                                  tooltip:
                                                      'Delete timetable entry',
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  onPressed: () =>
                                                      _deleteEntry(item),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${item.startTime} - ${item.endTime}',
                                            style: const TextStyle(
                                                color: AppColors.primary,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            item.subject,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 14),
                                          ),
                                          Text(
                                            'Teacher: ${item.teacherName}',
                                            style: TextStyle(
                                                color: Colors.grey.shade600,
                                                fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildEmptyDayState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const Icon(Icons.event_busy_rounded, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(
              'No Periods Scheduled for $_activeDay',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 4),
            const Text(
              'Weekly off / No teaching periods recorded for this day.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
