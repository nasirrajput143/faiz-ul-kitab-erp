import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/export/csv_export.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/repositories/attendance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/repositories/attendance_repository.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_bloc.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_event.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_state.dart';

class AttendanceSummaryPage extends StatelessWidget {
  final AttendanceRepository? repository;

  const AttendanceSummaryPage({super.key, this.repository});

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
      child: const AttendanceSummaryView(),
    );
  }
}

class AttendanceSummaryView extends StatefulWidget {
  const AttendanceSummaryView({super.key});

  @override
  State<AttendanceSummaryView> createState() => _AttendanceSummaryViewState();
}

class _AttendanceSummaryViewState extends State<AttendanceSummaryView> {
  DateTime _selectedDate = DateTime.now();
  String _selectedDepartment = 'ALL';
  String _selectedType = 'student';

  final List<String> _departments = const [
    'ALL',
    'Hifz Department',
    'Tajweed & Qiraat',
    'Dars-e-Nizami',
    'Primary Education',
  ];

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
          department: _selectedDepartment == 'ALL' ? null : _selectedDepartment,
        ),
      );
    }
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
            department: dept == 'ALL' ? null : dept,
          ),
        );
  }

  /// Exports the selected month's attendance records (respecting the
  /// current type/department filters) as CSV via the share sheet.
  Future<void> _exportMonthCsv() async {
    final start = DateTime(_selectedDate.year, _selectedDate.month, 1);
    final end = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);
    try {
      final records =
          await AttendanceRemoteDataSourceImpl().getAttendanceHistory(
        type: _selectedType,
        department: _selectedDepartment == 'ALL' ? null : _selectedDepartment,
        startDate: start,
        endDate: end,
      );
      if (!mounted) return;
      await exportCsvWithFeedback(
        context,
        filename: exportCsvFilename('attendance'),
        content: attendanceToCsv(records),
        rowCount: records.length,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Export failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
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
            department:
                _selectedDepartment == 'ALL' ? null : _selectedDepartment,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Retrieve user role to enforce UI-level role checks
    UserRole userRole = UserRole.admin;
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthenticatedState) {
        userRole = authState.user.role;
      }
    } catch (_) {}

    final canMarkAttendance = userRole == UserRole.admin ||
        userRole == UserRole.principal ||
        userRole == UserRole.teacher;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance Summary / حاضری رپورٹ'),
        actions: [
          CsvExportButton(
            tooltip: 'Export this month (CSV)',
            onPressed: _exportMonthCsv,
          ),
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
                      department: _selectedDepartment == 'ALL'
                          ? null
                          : _selectedDepartment,
                    ),
                  );
            },
          ),
        ],
      ),
      body: BlocBuilder<AttendanceBloc, AttendanceState>(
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
                        department: _selectedDepartment == 'ALL'
                            ? null
                            : _selectedDepartment,
                      ),
                    );
              },
            );
          }

          if (state is AttendanceRosterLoaded) {
            final roster = state.roster;
            int present = 0;
            int absent = 0;
            int lateCount = 0;
            int leave = 0;

            for (var r in roster) {
              switch (r.status) {
                case AttendanceStatus.present:
                  present++;
                  break;
                case AttendanceStatus.absent:
                  absent++;
                  break;
                case AttendanceStatus.late:
                  lateCount++;
                  break;
                case AttendanceStatus.leave:
                  leave++;
                  break;
              }
            }

            final totalTracked = roster.length;
            final attendancePercent = totalTracked > 0
                ? ((present + lateCount) / totalTracked * 100)
                : 0.0;

            return RefreshIndicator(
              onRefresh: () async {
                context.read<AttendanceBloc>().add(
                      LoadDailyRoster(
                        _selectedDate,
                        type: _selectedType,
                        department: _selectedDepartment == 'ALL'
                            ? null
                            : _selectedDepartment,
                      ),
                    );
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Portal Hero Header
                    const PortalHeroHeader(
                      title: 'Attendance Management Hub',
                      subtitle:
                          'Daily Roster, Leaves, Roll-Calls & Attendance Trends',
                      roleBadge: 'PORTAL / شعبہ حاضری',
                      icon: Icons.fact_check_rounded,
                    ),
                    const SizedBox(height: 16),

                    // Filter Controls: Segment Toggle & Department Dropdown
                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14.0, vertical: 10.0),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: SegmentedButton<String>(
                                segments: const [
                                  ButtonSegment(
                                    value: 'student',
                                    label: Text('Students'),
                                    icon: Icon(Icons.school_rounded, size: 14),
                                  ),
                                  ButtonSegment(
                                    value: 'staff',
                                    label: Text('Staff'),
                                    icon: Icon(Icons.badge_rounded, size: 14),
                                  ),
                                ],
                                selected: {_selectedType},
                                onSelectionChanged: (set) =>
                                    _onTypeChanged(set.first),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 3,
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
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Date Indicator Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Summary for: ${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.calendar_today_rounded,
                              size: 14),
                          label: const Text('Change Date'),
                          onPressed: () => _pickDate(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // 2. 4-Metric Statistics Bar
                    _buildAttendanceStats(
                      context,
                      theme,
                      totalTracked,
                      present,
                      absent,
                      attendancePercent.toStringAsFixed(1),
                    ),
                    const SizedBox(height: 20),

                    // 3. Operational Shortcuts Grid
                    Text(
                      'Attendance Operations & Sections / شعبہ جاتی خدمات',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    PortalShortcutGrid(
                      items: [
                        if (canMarkAttendance)
                          ShortcutItem(
                            label: 'Mark Attendance',
                            urduLabel: 'حاضری اندراج',
                            icon: Icons.how_to_reg_rounded,
                            color: AppColors.primary,
                            onTap: () =>
                                context.pushNamed(RouteNames.markAttendance),
                          ),
                        ShortcutItem(
                          label: 'Present Roster',
                          urduLabel: 'حاضر افراد',
                          icon: Icons.check_circle_rounded,
                          color: Colors.green.shade700,
                          badgeText: '$present',
                          onTap: () {
                            if (canMarkAttendance) {
                              context.pushNamed(
                                RouteNames.markAttendance,
                                queryParameters: {'filter': 'present'},
                              );
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Absent Roster',
                          urduLabel: 'غیر حاضر افراد',
                          icon: Icons.cancel_rounded,
                          color: Colors.red.shade700,
                          badgeText: '$absent',
                          onTap: () {
                            if (canMarkAttendance) {
                              context.pushNamed(
                                RouteNames.markAttendance,
                                queryParameters: {'filter': 'absent'},
                              );
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'On Leave Roster',
                          urduLabel: 'رخصت پر افراد',
                          icon: Icons.event_busy_rounded,
                          color: Colors.blue.shade700,
                          badgeText: '$leave',
                          onTap: () {
                            if (canMarkAttendance) {
                              context.pushNamed(
                                RouteNames.markAttendance,
                                queryParameters: {'filter': 'leave'},
                              );
                            }
                          },
                        ),
                        ShortcutItem(
                          label: 'Staff Directory',
                          urduLabel: 'اساتذہ ڈائریکٹری',
                          icon: Icons.badge_rounded,
                          color: Colors.indigo.shade600,
                          onTap: () =>
                              context.pushNamed(RouteNames.teachersList),
                        ),
                        ShortcutItem(
                          label: 'Reports & Analytics',
                          urduLabel: 'حاضری رپورٹس',
                          icon: Icons.analytics_rounded,
                          color: Colors.teal.shade700,
                          onTap: () =>
                              context.pushNamed(RouteNames.reportsOverview),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // 4. Detailed Status Breakdown Card
                    Text(
                      'Daily Attendance Status / یومیہ خلاصہ',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      elevation: 1.5,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(18.0),
                        child: Column(
                          children: [
                            _buildStatRow('Total Persons Tracked',
                                '$totalTracked', theme),
                            const Divider(height: 20),
                            _buildStatRow('Present (حاضر)', '$present', theme,
                                color: Colors.green.shade700),
                            const Divider(height: 20),
                            _buildStatRow('Absent (غیر حاضر)', '$absent', theme,
                                color: Colors.red.shade700),
                            const Divider(height: 20),
                            _buildStatRow('Late (تاخیر)', '$lateCount', theme,
                                color: Colors.orange.shade800),
                            const Divider(height: 20),
                            _buildStatRow('On Leave (رخصت)', '$leave', theme,
                                color: Colors.blue.shade700),
                            const Divider(height: 20),
                            _buildStatRow(
                              'Overall Attendance Rate',
                              '${attendancePercent.toStringAsFixed(1)}%',
                              theme,
                              color: AppColors.primary,
                              isBold: true,
                            ),
                          ],
                        ),
                      ),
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

  Widget _buildAttendanceStats(
    BuildContext context,
    ThemeData theme,
    int total,
    int present,
    int absent,
    String rate,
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
          _buildStatItem('Total Tracked', '$total', theme.primaryColor),
          _buildStatDivider(),
          _buildStatItem('Present', '$present', Colors.green.shade700),
          _buildStatDivider(),
          _buildStatItem('Absent', '$absent', Colors.red.shade700),
          _buildStatDivider(),
          _buildStatItem('Attendance %', '$rate%', AppColors.accent),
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

  Widget _buildStatRow(String label, String value, ThemeData theme,
      {Color? color, bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: isBold ? 15 : 14,
          ),
        ),
      ],
    );
  }
}
