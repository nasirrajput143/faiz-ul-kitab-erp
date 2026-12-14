import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/exams/presentation/widgets/published_exam_results_section.dart';
import 'package:faiz_ul_kitab/features/parent_portal/data/parent_children_datasource.dart';
import 'package:faiz_ul_kitab/features/parent_portal/data/portal_home_datasource.dart';
import 'package:faiz_ul_kitab/features/parent_portal/domain/portal_home_logic.dart';
import 'package:faiz_ul_kitab/features/parent_portal/presentation/widgets/portal_home_sections.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

/// Phase 8A parent portal home: child switcher (parent_links, many
/// siblings) over per-child cards — attendance %, fee dues, latest
/// published result, Hifz progress, today's timetable, diary/homework,
/// notices, upcoming events/holidays, leave apply + status, fee
/// payment history with receipt PDF, and report card PDF.
///
/// Strictly linked-only: children come from [ParentChildrenDataSource]
/// (parent_links + legacy fallback) and every section is loaded for
/// the selected child only; RLS enforces the same fence server-side.
/// Results shown are published exams only (plus legacy rows).
class ParentDashboardPage extends StatefulWidget {
  const ParentDashboardPage({super.key});

  @override
  State<ParentDashboardPage> createState() => _ParentDashboardPageState();
}

class _ParentDashboardPageState extends State<ParentDashboardPage> {
  final ParentChildrenDataSource _childrenDataSource =
      ParentChildrenDataSourceImpl();
  final PortalHomeDataSource _homeDataSource = PortalHomeDataSourceImpl();

  bool _isLoading = true;
  bool _isLoadingChild = false;
  String? _errorMessage;
  List<StudentModel> _linkedChildren = [];
  int _selectedChildIndex = 0;
  PortalHomeData? _home;

  @override
  void initState() {
    super.initState();
    _loadParentData();
  }

  Future<void> _loadParentData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final authState = context.read<AuthBloc>().state;
      final parentUserId =
          authState is AuthenticatedState ? authState.user.id : '';
      final children =
          await _childrenDataSource.getChildrenForParent(parentUserId);
      if (!mounted) return;
      setState(() {
        _linkedChildren = children;
        if (_selectedChildIndex >= children.length) {
          _selectedChildIndex = 0;
        }
      });
      if (children.isNotEmpty) {
        await _loadChildDetails(children[_selectedChildIndex]);
      }
      if (mounted) setState(() => _isLoading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              friendlyErrorMessage(e, action: 'load the parent portal');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadChildDetails(StudentModel child) async {
    // Clear the previous child's sections first so a switch never
    // shows one child's data under another child's name.
    if (mounted) {
      setState(() {
        _home = null;
        _isLoadingChild = true;
      });
    }
    final home = await _homeDataSource.loadForStudent(child, role: 'parent');
    if (!mounted) return;
    // A faster second switch may have superseded this load.
    if (_linkedChildren.isEmpty ||
        _linkedChildren[_selectedChildIndex].id != child.id) {
      return;
    }
    setState(() {
      _home = home;
      _isLoadingChild = false;
    });
  }

  void _onSelectChild(int index) {
    if (index >= 0 &&
        index < _linkedChildren.length &&
        index != _selectedChildIndex) {
      setState(() => _selectedChildIndex = index);
      _loadChildDetails(_linkedChildren[index]);
    }
  }

  Future<void> _applyLeave() async {
    await context.pushNamed(RouteNames.leaveApplications);
    if (mounted && _linkedChildren.isNotEmpty) {
      await _loadChildDetails(_linkedChildren[_selectedChildIndex]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title:
            Text('${context.tr('parent_portal')} / ${context.tr('app_name')}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: context.tr('refresh'),
            onPressed: _loadParentData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(
                  message: _errorMessage!,
                  onRetry: _loadParentData,
                )
              : _linkedChildren.isEmpty
                  ? _buildNoChildrenLinkedState(context)
                  : _buildParentDashboardView(context),
    );
  }

  Widget _buildParentDashboardView(BuildContext context) {
    final theme = Theme.of(context);
    final selectedChild = _linkedChildren[_selectedChildIndex];
    final home = _home;
    final hifz = home?.hifz;

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PortalHeroHeader(
            title: '${context.tr('welcome')}, ${selectedChild.fatherName}',
            subtitle:
                '${context.tr('parent_portal')} • ${_linkedChildren.length} '
                '${context.tr('students')}',
            roleBadge: 'PARENT PORTAL / والدین',
            icon: Icons.family_restroom_rounded,
          ),
          const SizedBox(height: 20),

          // Multi-child switching (siblings linked via parent_links).
          Text(
            context.tr('select_child'),
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(_linkedChildren.length, (index) {
                final child = _linkedChildren[index];
                final isSelected = index == _selectedChildIndex;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: ChoiceChip(
                    avatar: CircleAvatar(
                      backgroundColor:
                          isSelected ? Colors.white : AppColors.primary,
                      child: Text(
                        child.fullName.isNotEmpty ? child.fullName[0] : 'S',
                        style: TextStyle(
                          color: isSelected ? AppColors.primary : Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    label: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          child.fullName,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.white : Colors.black87,
                          ),
                        ),
                        Text(
                          '${context.tr('roll_number')} ${child.rollNumber}'
                          ' • ${child.gradeOrDepartment}',
                          style: TextStyle(
                            fontSize: 10,
                            color: isSelected
                                ? Colors.white70
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    selected: isSelected,
                    selectedColor: AppColors.primary,
                    backgroundColor: Colors.grey.shade100,
                    padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 12, vertical: 8),
                    onSelected: (_) => _onSelectChild(index),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 20),

          // Selected child profile card.
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 1.5,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.primary.withOpacity(0.12),
                    child: const Icon(Icons.school_rounded,
                        color: AppColors.primary, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedChild.fullName,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${context.tr('roll_number')}: '
                          '${selectedChild.rollNumber} • '
                          '${selectedChild.gradeOrDepartment}',
                          style: TextStyle(
                              color: Colors.grey.shade700, fontSize: 12),
                        ),
                        Text(
                          '${context.tr('guardian')}: '
                          '${selectedChild.fatherName} '
                          '(${selectedChild.guardianPhone})',
                          style: TextStyle(
                              color: Colors.grey.shade600, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          if (_isLoadingChild || home == null)
            const Padding(
              padding: EdgeInsetsDirectional.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            // Attendance % / fee dues / latest published result / Hifz.
            PortalMetricCards(
              data: home,
              onAttendanceTap: () =>
                  context.pushNamed(RouteNames.attendanceSummary),
              onFeesTap: () => context.pushNamed(RouteNames.feeVouchers),
              onResultTap: () => context.pushNamed(RouteNames.academicResults,
                  extra: selectedChild),
              onHifzTap: () => context.pushNamed(RouteNames.hifzProgress),
            ),

            // Published exam results detail (hides itself pre-SQL /
            // when nothing is published).
            PublishedExamResultsSection(
              rollNumber: selectedChild.rollNumber,
              studentId: selectedChild.id,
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
                  onTap: () => context.pushNamed(RouteNames.studentDiary,
                      extra: selectedChild),
                ),
                ShortcutItem(
                  label: context.tr('results'),
                  urduLabel: 'امتحانی نتائج',
                  icon: Icons.grade_rounded,
                  color: Colors.purple,
                  onTap: () => context.pushNamed(RouteNames.academicResults,
                      extra: selectedChild),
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
                  urduLabel: 'حفظ کی پیش رفت',
                  icon: Icons.menu_book_rounded,
                  color: Colors.teal,
                  badgeText: hifz != null ? 'Para ${hifz.currentPara}' : null,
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
                  label: context.tr('fees'),
                  urduLabel: 'فیس واؤچر',
                  icon: Icons.receipt_long_rounded,
                  color: AppColors.accent,
                  onTap: () => context.pushNamed(RouteNames.feeVouchers),
                ),
              ],
            ),
            const SizedBox(height: 24),

            PortalDiaryCard(
              data: home,
              onViewAll: () => context.pushNamed(RouteNames.studentDiary,
                  extra: selectedChild),
            ),
            const SizedBox(height: 20),
            PortalTimetableCard(
              data: home,
              onViewAll: () => context.pushNamed(RouteNames.timetableSchedule),
            ),
            const SizedBox(height: 20),

            // Daily Sabaq & teacher evaluation feed.
            if (hifz != null) ...[
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                elevation: 1.5,
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${context.tr('hifz_progress')} / سبق اور استاد کی رائے',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const Divider(height: 24),
                      _buildFeedRow('Sabaq (New Lesson)', hifz.sabaq,
                          Icons.menu_book_rounded, AppColors.primary),
                      const SizedBox(height: 12),
                      _buildFeedRow('Sabqi (Recent Revision)', hifz.sabqi,
                          Icons.history_edu_rounded, Colors.teal),
                      const SizedBox(height: 12),
                      _buildFeedRow('Manzil (Old Revision)', hifz.manzil,
                          Icons.menu_book_sharp, Colors.amber.shade800),
                      const SizedBox(height: 12),
                      _buildFeedRow(
                          'Evaluation Grade',
                          hifz.grade.name.toUpperCase(),
                          Icons.workspace_premium_rounded,
                          Colors.purple),
                      const Divider(height: 24),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.comment_bank_rounded,
                              size: 20, color: Colors.blue),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${context.tr('remarks')}:',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  hifz.teacherRemarks,
                                  style: TextStyle(
                                      color: Colors.grey.shade800,
                                      fontSize: 13,
                                      fontStyle: FontStyle.italic),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            PortalNoticesCard(
              notices: home.notices,
              error: home.sectionErrors['notices'],
              onViewAll: () => context.pushNamed(RouteNames.notices),
            ),
            const SizedBox(height: 20),
            PortalUpcomingEventsCard(
              events: portalUpcomingEvents(
                home.events,
                role: 'parent',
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
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }

  Widget _buildNoChildrenLinkedState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.family_restroom_rounded,
                size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No Children Linked / کوئی بچہ منسلک نہیں',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'There are no student profiles associated with your parent '
              'account. Please contact the madrasa administration.\n'
              'آپ کے والدین اکاؤنٹ سے کوئی طالب علم منسلک نہیں ہے۔ '
              'براہ کرم مدرسہ انتظامیہ سے رابطہ کریں۔',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadParentData,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.tr('retry')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedRow(String label, String value, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Text(
          '$label:',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(color: Colors.grey.shade800, fontSize: 13),
          ),
        ),
      ],
    );
  }
}
