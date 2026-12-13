import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';
import 'package:faiz_ul_kitab/features/timetable/data/datasources/timetable_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';

class TeacherProfilePage extends StatefulWidget {
  final String teacherId;
  final Teacher? initialTeacher;

  const TeacherProfilePage({
    super.key,
    required this.teacherId,
    this.initialTeacher,
  });

  @override
  State<TeacherProfilePage> createState() => _TeacherProfilePageState();
}

class _TeacherProfilePageState extends State<TeacherProfilePage> {
  final TeacherRemoteDataSource _teacherDataSource =
      TeacherRemoteDataSourceImpl();
  final TimetableRemoteDataSource _timetableDataSource =
      TimetableRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  Teacher? _teacher;
  List<TimetableModel> _schedule = [];
  bool _canManageStatus = false;
  bool _isUpdatingStatus = false;

  @override
  void initState() {
    super.initState();
    _loadTeacherData();
  }

  Future<void> _loadTeacherData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // Activate/deactivate is admin/principal only. AuthBloc may be absent
    // in standalone/test harnesses; then the toggle simply stays hidden.
    try {
      final authState = context.read<AuthBloc>().state;
      _canManageStatus = authState is AuthenticatedState &&
          (authState.user.role.name == 'admin' ||
              authState.user.role.name == 'principal');
    } catch (_) {
      _canManageStatus = false;
    }

    try {
      // Prefer the fresh database row so status changes (and refresh)
      // are reflected; fall back to the passed-in teacher when the
      // backend is unreachable or the row is not found.
      Teacher? teacher;
      try {
        final teachers = await _teacherDataSource.getTeachers();
        for (final t in teachers) {
          if (t.id == widget.teacherId || t.employeeId == widget.teacherId) {
            teacher = t;
            break;
          }
        }
      } catch (_) {}
      teacher ??= widget.initialTeacher;

      if (teacher == null) {
        if (mounted) {
          setState(() {
            _errorMessage =
                'Teacher record not found / استاد کا ریکارڈ نہیں ملا';
            _isLoading = false;
          });
        }
        return;
      }

      _teacher = teacher;

      List<TimetableModel> scheduleList = [];
      try {
        scheduleList =
            await _timetableDataSource.getTimetableForTeacher(teacher.name);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _schedule = scheduleList;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              friendlyErrorMessage(e, action: 'load the teacher profile');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleTeacherStatus() async {
    final teacher = _teacher;
    if (teacher == null || _isUpdatingStatus) return;
    final isActive = teacher.status.toLowerCase().trim() == 'active';
    final newStatus = isActive ? 'Inactive' : 'Active';
    setState(() => _isUpdatingStatus = true);
    try {
      await _teacherDataSource.updateTeacherStatus(teacher.id, newStatus);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isActive
              ? '${teacher.name} has been deactivated.'
              : '${teacher.name} has been activated.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadTeacherData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                friendlyErrorMessage(e, action: 'update the teacher status')),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_teacher?.name ?? 'Teacher Profile / استاد پروفائل'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: _loadTeacherData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(
                  message: _errorMessage!, onRetry: _loadTeacherData)
              : _buildTeacherProfile(context, theme),
    );
  }

  Widget _buildTeacherProfile(BuildContext context, ThemeData theme) {
    final teacher = _teacher!;
    final isActive = teacher.status.toLowerCase().trim() == 'active';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Profile Hero Header
          PortalHeroHeader(
            title: teacher.name,
            subtitle: '${teacher.designation} • ${teacher.department}',
            roleBadge: 'FACULTY / استاد محترم',
            icon: Icons.person_rounded,
          ),
          const SizedBox(height: 20),

          // 2. Status & Key Metrics Card
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(18.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatColumn(
                      'Employee ID', teacher.employeeId, theme.primaryColor),
                  Container(width: 1, height: 40, color: Colors.grey.shade300),
                  _buildStatColumn('Status', teacher.status,
                      isActive ? Colors.green.shade700 : Colors.red.shade700),
                  Container(width: 1, height: 40, color: Colors.grey.shade300),
                  _buildStatColumn(
                      'Classes', '${_schedule.length} Periods', Colors.indigo),
                ],
              ),
            ),
          ),
          if (_canManageStatus) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                text: isActive
                    ? 'Deactivate Teacher / غیر فعال کریں'
                    : 'Activate Teacher / فعال کریں',
                icon:
                    isActive ? Icons.person_off_rounded : Icons.person_rounded,
                isOutlined: isActive,
                isLoading: _isUpdatingStatus,
                onPressed: _isUpdatingStatus ? null : _toggleTeacherStatus,
              ),
            ),
          ],
          const SizedBox(height: 20),

          // 3. Detailed Information Card
          Text(
            'Personal & Professional Details / تفصیلات',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 1.5,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  _buildDetailRow(
                      Icons.badge_rounded, 'Designation', teacher.designation),
                  const Divider(height: 20),
                  _buildDetailRow(Icons.account_balance_rounded, 'Department',
                      teacher.department),
                  const Divider(height: 20),
                  _buildDetailRow(
                      Icons.phone_rounded, 'Phone Number', teacher.phone),
                  const Divider(height: 20),
                  _buildDetailRow(Icons.school_rounded, 'Qualification',
                      teacher.qualification),
                  const Divider(height: 20),
                  _buildDetailRow(
                    Icons.calendar_today_rounded,
                    'Joining Date',
                    '${teacher.joiningDate.day}/${teacher.joiningDate.month}/${teacher.joiningDate.year}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // 4. Assigned Timetable Schedule
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Weekly Teaching Schedule / تدریسی نظام الاوقات',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              TextButton.icon(
                icon: const Icon(Icons.schedule_rounded, size: 16),
                label: const Text('Full Timetable'),
                onPressed: () =>
                    context.pushNamed(RouteNames.timetableSchedule),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_schedule.isEmpty)
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.event_note_rounded,
                          size: 40, color: Colors.grey.shade400),
                      const SizedBox(height: 8),
                      Text(
                        'No specific timetable periods assigned yet.',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _schedule.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = _schedule[index];
                return Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 1,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: theme.primaryColor.withAlpha(25),
                      child:
                          Icon(Icons.class_rounded, color: theme.primaryColor),
                    ),
                    title: Text('${item.subject} (${item.department})',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                        '${item.dayOfWeek} • ${item.startTime} - ${item.endTime}'),
                    trailing: Text(item.roomNumber,
                        style: TextStyle(
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w600)),
                  ),
                );
              },
            ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, String value, Color color) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 4),
        Text(label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
      ],
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 14),
        Text(label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        const Spacer(),
        Text(value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      ],
    );
  }
}
