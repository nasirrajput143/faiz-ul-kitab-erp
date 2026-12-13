import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/features/exams/presentation/widgets/published_exam_results_section.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/parent_portal/data/parent_children_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/datasources/results_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/datasources/diary_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';
import 'package:faiz_ul_kitab/features/timetable/data/datasources/timetable_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';
import 'package:faiz_ul_kitab/features/notices/data/datasources/notices_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/notices/data/models/notice_model.dart';

class ParentDashboardPage extends StatefulWidget {
  const ParentDashboardPage({super.key});

  @override
  State<ParentDashboardPage> createState() => _ParentDashboardPageState();
}

class _ParentDashboardPageState extends State<ParentDashboardPage> {
  final ParentChildrenDataSource _childrenDataSource =
      ParentChildrenDataSourceImpl();
  final HifzRemoteDataSource _hifzDataSource = HifzRemoteDataSourceImpl();
  final FinanceRemoteDataSource _financeDataSource =
      FinanceRemoteDataSourceImpl();
  final ResultsRemoteDataSource _resultsDataSource =
      ResultsRemoteDataSourceImpl();
  final DiaryRemoteDataSource _diaryDataSource = DiaryRemoteDataSourceImpl();
  final TimetableRemoteDataSource _timetableDataSource =
      TimetableRemoteDataSourceImpl();
  final NoticesRemoteDataSource _noticesDataSource =
      NoticesRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  List<StudentModel> _linkedChildren = [];
  int _selectedChildIndex = 0;

  HifzRecordModel? _currentChildHifz;
  FeeVoucherModel? _currentChildFee;
  List<ExamResultModel> _currentChildResults = [];
  List<StudentDiaryModel> _currentChildDiaries = [];
  List<TimetableModel> _currentChildSchedule = [];
  List<NoticeModel> _notices = [];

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

      // Phase 3: children come from parent_links (many siblings per
      // parent), falling back to the legacy students.user_id link when
      // there are no links or the Phase 3 SQL has not run yet. The old
      // email/father-name guessing is gone: a parent only ever sees
      // children the office actually linked to their account, and RLS
      // enforces the same rule in the database.
      final children =
          await _childrenDataSource.getChildrenForParent(parentUserId);
      final notices =
          await _noticesDataSource.getNoticesForRole(role: 'parent');

      _linkedChildren = children;
      _notices = notices;
      if (_selectedChildIndex >= children.length) {
        _selectedChildIndex = 0;
      }
      if (children.isNotEmpty) {
        await _loadChildDetails(children[_selectedChildIndex]);
      }

      if (mounted) {
        setState(() {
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

  Future<void> _loadChildDetails(StudentModel child) async {
    // Clear the previous child's sections first so a switch never
    // shows one child's data under another child's name.
    if (mounted) {
      setState(() {
        _currentChildHifz = null;
        _currentChildFee = null;
        _currentChildResults = [];
        _currentChildDiaries = [];
        _currentChildSchedule = [];
      });
    }
    try {
      final hifzRecords =
          await _hifzDataSource.getHifzRecordsForStudent(child.rollNumber);
      final vouchers =
          await _financeDataSource.getVouchersForStudent(child.rollNumber);
      final results =
          await _resultsDataSource.getResultsForStudent(child.rollNumber);
      final diaries =
          await _diaryDataSource.getDiaryForStudent(child.rollNumber);
      final schedule = await _timetableDataSource
          .getTimetableForDepartment(child.gradeOrDepartment);

      if (mounted) {
        setState(() {
          _currentChildHifz = hifzRecords.isNotEmpty ? hifzRecords.first : null;
          _currentChildFee = vouchers.isNotEmpty ? vouchers.first : null;
          _currentChildResults = results;
          _currentChildDiaries = diaries;
          _currentChildSchedule = schedule;
        });
      }
    } catch (_) {}
  }

  void _onSelectChild(int index) {
    if (index >= 0 &&
        index < _linkedChildren.length &&
        index != _selectedChildIndex) {
      setState(() {
        _selectedChildIndex = index;
      });
      _loadChildDetails(_linkedChildren[index]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Parent Portal / والدین پورٹل'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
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
    final hifz = _currentChildHifz;
    final fee = _currentChildFee;

    final completedParas = hifz?.totalParasCompleted ?? 0;
    final currentPara = hifz?.currentPara;

    double totalMax = 0;
    double totalObt = 0;
    for (final r in _currentChildResults) {
      totalMax += r.totalMarks;
      totalObt += r.obtainedMarks;
    }
    final overallPct = totalMax > 0 ? (totalObt / totalMax) * 100 : 0.0;
    final overallGrade =
        totalMax <= 0 ? '—' : gradeForPercentage(overallPct);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Parent Hero Header
          PortalHeroHeader(
            title: 'Welcome, ${selectedChild.fatherName}',
            subtitle:
                'Family & Academic Overview • ${_linkedChildren.length} Linked Children',
            roleBadge: 'PARENT PORTAL / والدین',
            icon: Icons.family_restroom_rounded,
          ),

          const SizedBox(height: 20),

          // Multi-Child Switching Tabs
          Text(
            'Select Child / بچہ منتخب کریں',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(_linkedChildren.length, (index) {
                final child = _linkedChildren[index];
                final isSelected = index == _selectedChildIndex;

                return Padding(
                  padding: const EdgeInsets.only(right: 12.0),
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
                          'Roll # ${child.rollNumber}',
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    onSelected: (_) => _onSelectChild(index),
                  ),
                );
              }),
            ),
          ),

          const SizedBox(height: 20),

          // Selected Child Profile Card
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 1.5,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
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
                          'Roll No: ${selectedChild.rollNumber} • ${selectedChild.gradeOrDepartment}',
                          style: TextStyle(
                              color: Colors.grey.shade700, fontSize: 12),
                        ),
                        Text(
                          'Guardian: ${selectedChild.fatherName} (${selectedChild.guardianPhone})',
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

          // Core 4-Metric Glance
          Text(
            'Academic & Madrasa Overview / مجموعی تعلیمی صورتحال',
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
                    title: 'Attendance',
                    value: '—',
                    subtitle: 'No Records / ریکارڈ نہیں',
                    icon: Icons.fact_check_rounded,
                    color: AppColors.primaryLight,
                  ),
                  _buildMetricCard(
                    context,
                    title: 'Grade / Position',
                    value: overallGrade,
                    subtitle: totalMax > 0
                        ? '${overallPct.toStringAsFixed(1)}% Marks'
                        : 'No Results / نتیجہ نہیں',
                    icon: Icons.workspace_premium_rounded,
                    color: Colors.purple,
                  ),
                  _buildMetricCard(
                    context,
                    title: 'Hifz Tracker',
                    value: currentPara != null ? 'Para $currentPara' : '—',
                    subtitle: '$completedParas Completed',
                    icon: Icons.menu_book_rounded,
                    color: Colors.teal,
                  ),
                  _buildMetricCard(
                    context,
                    title: 'Fee Status',
                    value: fee?.status.name.toUpperCase() ?? '—',
                    subtitle: fee != null
                        ? 'PKR ${fee.totalAmount.toInt()}'
                        : 'No Voucher / واؤچر نہیں',
                    icon: Icons.receipt_long_rounded,
                    color: AppColors.accent,
                  ),
                ],
              );
            },
          ),

          // Phase 6c: published exam results for the selected child
          // (hides itself pre-SQL / when nothing is published).
          PublishedExamResultsSection(
            rollNumber: selectedChild.rollNumber,
            studentId: selectedChild.id,
          ),

          const SizedBox(height: 24),

          // Master 8-Tile Shortcut Grid
          Text(
            'Quick Features / فوری سہولیات',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          PortalShortcutGrid(
            items: [
              ShortcutItem(
                label: 'Child Diary',
                urduLabel: 'روزنامچہ و اسباق',
                icon: Icons.book_rounded,
                color: Colors.indigo,
                onTap: () => context.pushNamed(RouteNames.studentDiary,
                    extra: selectedChild),
              ),
              ShortcutItem(
                label: 'Child Results',
                urduLabel: 'امتحانی نتائج',
                icon: Icons.grade_rounded,
                color: Colors.purple,
                onTap: () => context.pushNamed(RouteNames.academicResults,
                    extra: selectedChild),
              ),
              ShortcutItem(
                label: 'Performance',
                urduLabel: 'مجموعی رپورٹ',
                icon: Icons.insights_rounded,
                color: Colors.teal.shade700,
                onTap: () => context.pushNamed(RouteNames.academicPerformance),
              ),
              ShortcutItem(
                label: 'Attendance',
                urduLabel: 'حاضری ریکارڈ',
                icon: Icons.fact_check_rounded,
                color: AppColors.primaryLight,
                onTap: () => context.pushNamed(RouteNames.attendanceSummary),
              ),
              ShortcutItem(
                label: 'Hifz Tracker',
                urduLabel: 'حفظ کی پیش رفت',
                icon: Icons.menu_book_rounded,
                color: Colors.teal,
                badgeText: currentPara != null ? 'Para $currentPara' : null,
                onTap: () => context.pushNamed(RouteNames.hifzProgress),
              ),
              ShortcutItem(
                label: 'Timetable',
                urduLabel: 'ٹائم ٹیبل',
                icon: Icons.schedule_rounded,
                color: Colors.blue,
                onTap: () => context.pushNamed(RouteNames.timetableSchedule),
              ),
              ShortcutItem(
                label: 'Notices',
                urduLabel: 'نوٹس و اعلانات',
                icon: Icons.campaign_rounded,
                color: Colors.orange,
                badgeText:
                    _notices.isNotEmpty ? '${_notices.length} New' : null,
                onTap: () => context.pushNamed(RouteNames.notices),
              ),
              ShortcutItem(
                label: 'Fee Vouchers',
                urduLabel: 'فیس واؤچر',
                icon: Icons.receipt_long_rounded,
                color: AppColors.accent,
                badgeText: fee?.status.name.toUpperCase(),
                onTap: () => context.pushNamed(RouteNames.feeVouchers),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Today's Diary & Homework Preview for Selected Child
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.indigo.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.menu_book_rounded,
                                color: Colors.indigo, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Today\'s Homework & Diary (${selectedChild.fullName})',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () => context.pushNamed(
                            RouteNames.studentDiary,
                            extra: selectedChild),
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  if (_currentChildDiaries.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12.0),
                      child: Text('No homework assigned for today.'),
                    )
                  else
                    ..._currentChildDiaries.take(2).map((d) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(d.subject,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14)),
                                Text('Teacher: ${d.teacherName}',
                                    style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 11)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text('HW: ${d.homework}',
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.black87)),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Daily Sabaq & Teacher Evaluation Feed
          if (hifz != null)
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              elevation: 1.5,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily Sabaq & Ustad Remarks / سبق اور استاد کی رائے',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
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
                              const Text(
                                'Ustad Remarks:',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13),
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

          // Today's Timetable Preview
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.schedule_rounded,
                                color: Colors.blue, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Class Timetable (${selectedChild.gradeOrDepartment})',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () =>
                            context.pushNamed(RouteNames.timetableSchedule),
                        child: const Text('Full Schedule'),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  if (_currentChildSchedule.isEmpty)
                    const Text('No classes scheduled for today.')
                  else
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: _currentChildSchedule.take(3).map((item) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.blue.shade100),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.subject,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: Colors.blue)),
                              Text('${item.startTime} - ${item.endTime}',
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.black87)),
                              Text(item.teacherName,
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey.shade600)),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // High Priority Notices Banner
          if (_notices.isNotEmpty)
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              color: Colors.orange.shade50,
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.campaign_rounded,
                            color: Colors.orange, size: 22),
                        const SizedBox(width: 8),
                        Text(
                          'Madrasa Notice for Parents / والدین کے لیے اہم اطلاع',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Colors.orange.shade900),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _notices.first.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _notices.first.content,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black87),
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

  Widget _buildNoChildrenLinkedState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.family_restroom_rounded,
                size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No Children Linked',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'There are no student profiles associated with your parent account. Please contact the madrasa administration.',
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
              label: const Text('Check Again'),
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
    required String subtitle,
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
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey.shade600,
                        fontSize: 10,
                      ),
                ),
              ],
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
