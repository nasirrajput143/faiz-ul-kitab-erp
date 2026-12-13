import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';

class TeacherDashboardPage extends StatefulWidget {
  const TeacherDashboardPage({super.key});

  @override
  State<TeacherDashboardPage> createState() => _TeacherDashboardPageState();
}

class _TeacherDashboardPageState extends State<TeacherDashboardPage> {
  final TeacherRemoteDataSource _teacherDataSource =
      TeacherRemoteDataSourceImpl();
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();
  final HifzRemoteDataSource _hifzDataSource = HifzRemoteDataSourceImpl();

  bool _isLoading = true;
  TeacherModel? _teacher;
  List<StudentModel> _assignedStudents = [];
  int _sabaqEntriesCount = 0;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDynamicTeacherData();
  }

  Future<void> _loadDynamicTeacherData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authState = context.read<AuthBloc>().state;
      String teacherEmail = '';

      if (authState is AuthenticatedState) {
        teacherEmail = authState.user.email;
      }

      // 1. Dynamic Teacher Identity Resolution
      final teacher = await _teacherDataSource.getTeacherByEmail(teacherEmail);

      if (teacher != null) {
        // 2. Fetch students scoped to the teacher's department
        final allStudents = await _studentDataSource.getStudents();
        final scopedStudents = allStudents.where((s) {
          if (teacher.department.contains('Hifz')) {
            return s.isHifzStudent || s.gradeOrDepartment.contains('Hifz');
          } else {
            return !s.isHifzStudent ||
                s.gradeOrDepartment.contains(teacher.department);
          }
        }).toList();

        // 3. Fetch Hifz records count
        final hifzRecords = await _hifzDataSource.getHifzRecords();

        if (mounted) {
          setState(() {
            _teacher = teacher;
            _assignedStudents = scopedStudents;
            _sabaqEntriesCount = hifzRecords.length;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _teacher = null;
            _isLoading = false;
          });
        }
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher Portal / استادی پورٹل'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: _loadDynamicTeacherData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? _buildErrorState(context, _errorMessage!)
              : _teacher == null
                  ? _buildUnlinkedTeacherState(context)
                  : _buildDynamicTeacherView(context, primaryColor, theme),
    );
  }

  Widget _buildDynamicTeacherView(
      BuildContext context, Color primaryColor, ThemeData theme) {
    final teacher = _teacher!;
    final totalAssigned = _assignedStudents.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Professional Modern Portal Hero Header
          PortalHeroHeader(
            title: 'Mohtaram ${teacher.name}',
            subtitle:
                'Emp ID: ${teacher.employeeId} • ${teacher.department.toUpperCase()}',
            roleBadge: 'TEACHER PORTAL / استاذ پورٹل',
            icon: Icons.co_present_rounded,
          ),

          const SizedBox(height: 20),

          // Dynamic Class Roster Metrics Overview
          Text(
            'Today\'s Class Overview / آج کا کلاس اوورویو',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth > 650;
              return GridView.count(
                crossAxisCount: isWide ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: isWide ? 1.5 : 1.3,
                children: [
                  _buildMetricCard(
                    context,
                    title: 'Assigned Roster',
                    value: '$totalAssigned Students',
                    icon: Icons.people_alt_rounded,
                    color: Colors.blue,
                  ),
                  _buildMetricCard(
                    context,
                    title: 'Today\'s Attendance',
                    value: '— Not Marked',
                    icon: Icons.how_to_reg_rounded,
                    color: AppColors.primaryLight,
                  ),
                  _buildMetricCard(
                    context,
                    title: 'Sabaq Entries',
                    value: '$_sabaqEntriesCount Logged',
                    icon: Icons.menu_book_rounded,
                    color: AppColors.accent,
                  ),
                  _buildMetricCard(
                    context,
                    title: 'Designation',
                    value: teacher.designation,
                    icon: Icons.workspace_premium_rounded,
                    color: Colors.purple,
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 24),

          // Teacher Quick Action Suite
          Text(
            'Teacher Quick Actions / فوری استادی اقدامات',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          PortalShortcutGrid(
            items: [
              ShortcutItem(
                label: 'Student Roster',
                urduLabel: 'طلباء ڈائریکٹری',
                icon: Icons.groups_rounded,
                color: AppColors.primary,
                badgeText: '$totalAssigned Students',
                onTap: () => context.pushNamed(RouteNames.teacherRoster),
              ),
              ShortcutItem(
                label: 'Diary Entry',
                urduLabel: 'روزنامچہ و اسباق',
                icon: Icons.edit_note_rounded,
                color: Colors.indigo,
                onTap: () => context.pushNamed(RouteNames.teacherDiaryManage),
              ),
              ShortcutItem(
                label: 'Mark Attendance',
                urduLabel: 'حاضری لگائیں',
                icon: Icons.check_circle_rounded,
                color: Colors.teal.shade700,
                onTap: () => context.pushNamed(RouteNames.markAttendance),
              ),
              ShortcutItem(
                label: 'Record Sabaq',
                urduLabel: 'سبق کا اندراج',
                icon: Icons.auto_stories_rounded,
                color: AppColors.accent,
                onTap: () => context.pushNamed(RouteNames.hifzRecord),
              ),
              ShortcutItem(
                label: 'Result Entry',
                urduLabel: 'نتائج کا اندراج',
                icon: Icons.grade_rounded,
                color: Colors.purple,
                onTap: () => context.pushNamed(RouteNames.resultEntry),
              ),
              ShortcutItem(
                label: 'Notices',
                urduLabel: 'نوٹس و اعلانات',
                icon: Icons.campaign_rounded,
                color: Colors.orange,
                onTap: () => context.pushNamed(RouteNames.notices),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Today's Class Schedule Banner
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 1.5,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.schedule_rounded, color: primaryColor),
                          const SizedBox(width: 8),
                          Text(
                            'Active Class Schedule / آج کا اوقات کار',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Chip(
                        label: const Text('SESSION ACTIVE'),
                        backgroundColor: Colors.green.withOpacity(0.15),
                        labelStyle: TextStyle(
                          color: Colors.green.shade800,
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  _buildScheduleItem(
                    time: '07:30 AM - 10:00 AM',
                    subject: 'Subah Halqa — Daily Sabaq Listening',
                    room: 'Halaqah 3 / Room 102',
                  ),
                  const SizedBox(height: 8),
                  _buildScheduleItem(
                    time: '10:30 AM - 12:30 PM',
                    subject: 'Sabqi & Manzil Revision Session',
                    room: 'Main Hall A',
                  ),
                  const SizedBox(height: 8),
                  _buildScheduleItem(
                    time: '02:00 PM - 04:00 PM',
                    subject: 'Tajweed & Nazra Practice',
                    room: 'Classroom 4B',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnlinkedTeacherState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off_rounded,
                size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'Teacher Profile Not Linked / استادی ریکارڈ منسلک نہیں',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Your authenticated staff login is active, but your teacher assignment profile has not yet been linked by the administration.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadDynamicTeacherData,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry Connection'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              'Failed to Load Teacher Portal Data',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadDynamicTeacherData,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard(
    BuildContext context, {
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color, size: 22),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              title,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey.shade600,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleItem({
    required String time,
    required String subject,
    required String room,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.access_time_filled_rounded,
              size: 16, color: Colors.grey),
          const SizedBox(width: 8),
          Text(
            time,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subject,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13),
                ),
                Text(
                  room,
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
