import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/exams/presentation/widgets/published_exam_results_section.dart';
import 'package:faiz_ul_kitab/features/parent_portal/data/portal_home_datasource.dart';
import 'package:faiz_ul_kitab/features/parent_portal/domain/portal_home_logic.dart';
import 'package:faiz_ul_kitab/features/parent_portal/presentation/widgets/portal_home_sections.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

/// Phase 8A student portal home: the same cards/sections as the
/// parent portal, scoped to the signed-in student themself —
/// attendance %, fee dues, latest published result, Hifz progress,
/// today's timetable, diary/homework, notices, upcoming
/// events/holidays, leave apply + status, fee payment history with
/// receipt PDF, and report card PDF.
///
/// Self resolution is students.user_id first (the account link the
/// office creates), falling back to the legacy email match. RLS
/// fences every section read to this student; results are published
/// exams only (plus legacy rows).
class StudentDashboardPage extends StatefulWidget {
  const StudentDashboardPage({super.key});

  @override
  State<StudentDashboardPage> createState() => _StudentDashboardPageState();
}

class _StudentDashboardPageState extends State<StudentDashboardPage> {
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();
  final PortalHomeDataSource _homeDataSource = PortalHomeDataSourceImpl();

  bool _isLoading = true;
  StudentModel? _student;
  PortalHomeData? _home;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDynamicStudentData();
  }

  Future<void> _loadDynamicStudentData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final authState = context.read<AuthBloc>().state;
      StudentModel? student;
      if (authState is AuthenticatedState) {
        // Linked account first; email only as the legacy fallback.
        student =
            await _studentDataSource.getStudentByUserId(authState.user.id);
        student ??=
            await _studentDataSource.getStudentByEmail(authState.user.email);
      }
      if (!mounted) return;
      if (student == null) {
        setState(() {
          _student = null;
          _home = null;
          _isLoading = false;
        });
        return;
      }
      final home =
          await _homeDataSource.loadForStudent(student, role: 'student');
      if (!mounted) return;
      setState(() {
        _student = student;
        _home = home;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              friendlyErrorMessage(e, action: 'load the student portal');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _applyLeave() async {
    await context.pushNamed(RouteNames.leaveApplications);
    if (mounted) await _loadDynamicStudentData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title:
            Text('${context.tr('student_portal')} / ${context.tr('app_name')}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: context.tr('refresh'),
            onPressed: _loadDynamicStudentData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? _buildErrorState(context, _errorMessage!)
              : _student == null || _home == null
                  ? _buildUnlinkedStudentState(context)
                  : _buildDynamicStudentView(context),
    );
  }

  Widget _buildDynamicStudentView(BuildContext context) {
    final theme = Theme.of(context);
    final student = _student!;
    final home = _home!;
    final hifz = home.hifz;
    final completedParas = hifz?.totalParasCompleted ?? 0;
    final currentPara = hifz?.currentPara;

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PortalHeroHeader(
            title: student.fullName,
            subtitle: '${context.tr('roll_number')}: ${student.rollNumber} • '
                '${student.gradeOrDepartment}\n'
                '${context.tr('guardian')}: ${student.fatherName}',
            roleBadge: 'STUDENT PORTAL / طالب علم',
            icon: Icons.school_rounded,
          ),
          const SizedBox(height: 20),

          // Attendance % / fee dues / latest published result / Hifz.
          PortalMetricCards(
            data: home,
            onAttendanceTap: () =>
                context.pushNamed(RouteNames.attendanceSummary),
            onResultTap: () => context.pushNamed(RouteNames.academicResults),
            onHifzTap: () => context.pushNamed(RouteNames.hifzProgress),
          ),

          // Published exam results detail (hides itself pre-SQL /
          // when nothing is published).
          PublishedExamResultsSection(
            rollNumber: student.rollNumber,
            studentId: student.id,
          ),
          const SizedBox(height: 24),

          Text(
            context.tr('quick_actions'),
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          PortalShortcutGrid(
            items: [
              ShortcutItem(
                label: context.tr('diary'),
                urduLabel: 'روزنامچہ و اسباق',
                icon: Icons.book_rounded,
                color: Colors.indigo,
                onTap: () => context.pushNamed(RouteNames.studentDiary),
              ),
              ShortcutItem(
                label: context.tr('results'),
                urduLabel: 'امتحانی نتائج',
                icon: Icons.grade_rounded,
                color: Colors.purple,
                onTap: () => context.pushNamed(RouteNames.academicResults),
              ),
              ShortcutItem(
                label: context.tr('attendance'),
                urduLabel: 'حاضری ریکارڈ',
                icon: Icons.fact_check_rounded,
                color: AppColors.primaryLight,
                onTap: () => context.pushNamed(RouteNames.attendanceSummary),
              ),
              ShortcutItem(
                label: context.tr('hifz_progress'),
                urduLabel: 'حفظ و سبق',
                icon: Icons.menu_book_rounded,
                color: Colors.teal,
                badgeText: currentPara != null ? 'Para $currentPara' : null,
                onTap: () => context.pushNamed(RouteNames.hifzProgress),
              ),
              ShortcutItem(
                label: context.tr('timetable'),
                urduLabel: 'نظام الاوقات',
                icon: Icons.schedule_rounded,
                color: Colors.blue,
                onTap: () => context.pushNamed(RouteNames.timetableSchedule),
              ),
              ShortcutItem(
                label: context.tr('notices'),
                urduLabel: 'اعلانات',
                icon: Icons.campaign_rounded,
                color: Colors.orange,
                badgeText:
                    home.notices.isNotEmpty ? '${home.notices.length}' : null,
                onTap: () => context.pushNamed(RouteNames.notices),
              ),
              ShortcutItem(
                label: context.tr('leave'),
                urduLabel: 'رخصت کی درخواست',
                icon: Icons.event_busy_rounded,
                color: Colors.deepPurple,
                onTap: _applyLeave,
              ),
              ShortcutItem(
                label: context.tr('calendar'),
                urduLabel: 'کیلنڈر و چھٹیاں',
                icon: Icons.event_rounded,
                color: Colors.teal.shade700,
                onTap: () => context.pushNamed(RouteNames.calendar),
              ),
            ],
          ),
          const SizedBox(height: 24),

          PortalDiaryCard(
            data: home,
            onViewAll: () => context.pushNamed(RouteNames.studentDiary),
          ),
          const SizedBox(height: 20),
          PortalTimetableCard(
            data: home,
            onViewAll: () => context.pushNamed(RouteNames.timetableSchedule),
          ),
          const SizedBox(height: 20),
          PortalNoticesCard(
            notices: home.notices,
            error: home.sectionErrors['notices'],
            onViewAll: () => context.pushNamed(RouteNames.notices),
          ),
          const SizedBox(height: 20),
          PortalUpcomingEventsCard(
            events: portalUpcomingEvents(
              home.events,
              role: 'student',
              from: DateTime.now(),
            ),
            error: home.sectionErrors['events'],
            onViewAll: () => context.pushNamed(RouteNames.calendar),
          ),
          const SizedBox(height: 20),
          PortalLeaveCard(
            applications: home.leaveApplications,
            error: home.sectionErrors['leave'],
            onApply: _applyLeave,
          ),
          const SizedBox(height: 20),
          PortalFeeHistoryCard(data: home),
          const SizedBox(height: 20),
          PortalReportCardCard(data: home),
          const SizedBox(height: 20),

          // 30-Para Hifz visualizer.
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 1.5,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.menu_book_rounded,
                          color: Color(0xFFD4AF37)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${context.tr('hifz_progress')} / 30 ${context.tr('para')}',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Chip(
                        label: Text(
                            '$completedParas / 30 ${context.tr('completed')}'),
                        backgroundColor:
                            const Color(0xFFD4AF37).withOpacity(0.2),
                        labelStyle: const TextStyle(
                          color: Color(0xFF8B6B00),
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 6,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 6,
                      childAspectRatio: 1.1,
                    ),
                    itemCount: 30,
                    itemBuilder: (context, index) {
                      final paraNumber = index + 1;
                      final isCompleted = paraNumber <= completedParas;
                      final isCurrent = paraNumber == currentPara;
                      Color tileColor = Colors.grey.shade200;
                      Color textColor = Colors.grey.shade600;
                      Color borderColor = Colors.transparent;
                      if (isCompleted) {
                        tileColor = const Color(0xFFD4AF37);
                        textColor = Colors.white;
                      } else if (isCurrent) {
                        tileColor = AppColors.primary.withOpacity(0.2);
                        textColor = AppColors.primary;
                        borderColor = AppColors.primary;
                      }
                      return Tooltip(
                        message: 'Para $paraNumber: '
                            '${isCompleted ? "Completed" : (isCurrent ? "In Progress" : "Pending")}',
                        child: Container(
                          decoration: BoxDecoration(
                            color: tileColor,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor, width: 1.5),
                          ),
                          child: Center(
                            child: Text(
                              '$paraNumber',
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildLegendItem(
                          const Color(0xFFD4AF37), 'Completed (مکمل)'),
                      _buildLegendItem(
                          AppColors.primary.withOpacity(0.5), 'Current (جاری)'),
                      _buildLegendItem(Colors.grey.shade300, 'Pending (باقی)'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildUnlinkedStudentState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off_rounded,
                size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No Student Profile Linked / طالب علم ریکارڈ منسلک نہیں',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Your login is not associated with an enrolled student '
              'record. Please contact the administrator.\n'
              'آپ کا لاگ ان کسی طالب علم ریکارڈ سے منسلک نہیں ہے۔ '
              'براہ کرم منتظم سے رابطہ کریں۔',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadDynamicStudentData,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.tr('retry')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 64, color: Colors.redAccent),
            const SizedBox(height: 16),
            Text(
              'Unable to Load Student Data / ڈیٹا لوڈ نہیں ہو سکا',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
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
              onPressed: _loadDynamicStudentData,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.tr('retry')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(fontSize: 11, color: Colors.black87)),
      ],
    );
  }
}
