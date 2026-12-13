import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/features/exams/presentation/widgets/published_exam_results_section.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/datasources/results_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/datasources/diary_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/timetable/data/datasources/timetable_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/notices/data/datasources/notices_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';
import 'package:faiz_ul_kitab/features/notices/data/models/notice_model.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';

class StudentDashboardPage extends StatefulWidget {
  const StudentDashboardPage({super.key});

  @override
  State<StudentDashboardPage> createState() => _StudentDashboardPageState();
}

class _StudentDashboardPageState extends State<StudentDashboardPage> {
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();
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
  StudentModel? _student;
  HifzRecordModel? _hifzRecord;
  FeeVoucherModel? _feeVoucher;
  List<ExamResultModel> _examResults = [];
  List<StudentDiaryModel> _diaries = [];
  List<TimetableModel> _schedule = [];
  List<NoticeModel> _notices = [];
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
      String studentEmail = '';

      if (authState is AuthenticatedState) {
        studentEmail = authState.user.email;
      }

      final student = await _studentDataSource.getStudentByEmail(studentEmail);

      if (student != null) {
        final hifzRecords =
            await _hifzDataSource.getHifzRecordsForStudent(student.rollNumber);
        final vouchers =
            await _financeDataSource.getVouchersForStudent(student.rollNumber);
        final results =
            await _resultsDataSource.getResultsForStudent(student.rollNumber);
        final diaries =
            await _diaryDataSource.getDiaryForStudent(student.rollNumber);
        final schedule = await _timetableDataSource
            .getTimetableForDepartment(student.gradeOrDepartment);
        final notices = await _noticesDataSource.getNoticesForRole(
            role: 'student', department: student.gradeOrDepartment);

        if (mounted) {
          setState(() {
            _student = student;
            _hifzRecord = hifzRecords.isNotEmpty ? hifzRecords.first : null;
            _feeVoucher = vouchers.isNotEmpty ? vouchers.first : null;
            _examResults = results;
            _diaries = diaries;
            _schedule = schedule;
            _notices = notices;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _student = null;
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
        title: const Text('Student Portal / طالب علم پورٹل'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: _loadDynamicStudentData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? _buildErrorState(context, _errorMessage!)
              : _student == null
                  ? _buildUnlinkedStudentState(context)
                  : _buildDynamicStudentView(context, primaryColor, theme),
    );
  }

  Widget _buildDynamicStudentView(
      BuildContext context, Color primaryColor, ThemeData theme) {
    final student = _student!;
    final hifz = _hifzRecord;
    final fee = _feeVoucher;

    final completedParas = hifz?.totalParasCompleted ?? 0;
    final currentPara = hifz?.currentPara;

    double totalMax = 0;
    double totalObt = 0;
    for (final r in _examResults) {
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
          // Professional Modern Portal Hero Header with Father Name & Department
          PortalHeroHeader(
            title: student.fullName,
            subtitle:
                'Roll No: ${student.rollNumber} • ${student.gradeOrDepartment}\nFather: ${student.fatherName}',
            roleBadge: 'STUDENT PORTAL / طالب علم',
            icon: Icons.school_rounded,
          ),

          const SizedBox(height: 20),

          // Dynamic Performance Metric Overview (4 Master Glance Tiles)
          Text(
            'Academic Overview / تعلیمی صورتحال',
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
                    title: 'Academic Grade',
                    value: overallGrade,
                    subtitle: totalMax > 0
                        ? '${overallPct.toStringAsFixed(1)}% Aggregate'
                        : 'No Results / نتیجہ نہیں',
                    icon: Icons.workspace_premium_rounded,
                    color: Colors.purple,
                  ),
                  _buildMetricCard(
                    context,
                    title: 'Hifz Target',
                    value: currentPara != null ? 'Para $currentPara' : '—',
                    subtitle: '$completedParas / 30 Completed',
                    icon: Icons.auto_stories_rounded,
                    color: AppColors.accent,
                  ),
                  _buildMetricCard(
                    context,
                    title: 'Fee Status',
                    value: fee?.status.name.toUpperCase() ?? '—',
                    subtitle: fee != null
                        ? 'PKR ${fee.paidAmount.toInt()} Paid'
                        : 'No Voucher / واؤچر نہیں',
                    icon: Icons.verified_rounded,
                    color: Colors.blue,
                  ),
                ],
              );
            },
          ),

          // Phase 6c: my published exam results (hides itself
          // pre-SQL / when nothing is published).
          PublishedExamResultsSection(
            rollNumber: student.rollNumber,
            studentId: student.id,
          ),

          const SizedBox(height: 24),

          // Feature Shortcuts Grid (8 Master Shortcuts)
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
                label: 'Daily Diary',
                urduLabel: 'روزنامچہ و اسباق',
                icon: Icons.book_rounded,
                color: Colors.indigo,
                onTap: () => context.pushNamed(RouteNames.studentDiary),
              ),
              ShortcutItem(
                label: 'Exam Results',
                urduLabel: 'امتحانی نتائج',
                icon: Icons.grade_rounded,
                color: Colors.purple,
                onTap: () => context.pushNamed(RouteNames.academicResults),
              ),
              ShortcutItem(
                label: 'Performance',
                urduLabel: 'مجموعی کارکردگی',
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
                label: 'Hifz Progress',
                urduLabel: 'حفظ و سبق',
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
                urduLabel: 'اعلانات',
                icon: Icons.campaign_rounded,
                color: Colors.orange,
                badgeText:
                    _notices.isNotEmpty ? '${_notices.length} New' : null,
                onTap: () => context.pushNamed(RouteNames.notices),
              ),
              ShortcutItem(
                label: 'Fee Voucher',
                urduLabel: 'فیس واؤچر',
                icon: Icons.receipt_long_rounded,
                color: AppColors.accent,
                badgeText: fee?.status.name.toUpperCase(),
                onTap: () => context.pushNamed(RouteNames.feeVouchers),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Today's Diary & Homework Quick Peek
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
                            'Today\'s Homework & Diary / آج کا سبق و ہوم ورک',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () =>
                            context.pushNamed(RouteNames.studentDiary),
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  if (_diaries.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12.0),
                      child: Text(
                          'No homework assigned for today. All caught up!'),
                    )
                  else
                    ..._diaries.take(2).map((d) {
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

          // Today's Timetable Schedule Ticker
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
                            'Today\'s Class Schedule / آج کا ٹائم ٹیبل',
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
                  if (_schedule.isEmpty)
                    const Text('No classes scheduled for today.')
                  else
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: _schedule.take(3).map((item) {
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
                          'Urgent Madrasa Notice / اہم اعلان',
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

          const SizedBox(height: 20),

          // Dynamic 30-Para Hifz Visualizer Grid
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
                          const Icon(Icons.menu_book_rounded,
                              color: Color(0xFFD4AF37)),
                          const SizedBox(width: 8),
                          Text(
                            '30 Para Hifz Progress Visualizer',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Chip(
                        label: Text('$completedParas Paras Completed'),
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
                        message:
                            'Para $paraNumber: ${isCompleted ? "Completed" : (isCurrent ? "In Progress" : "Pending")}',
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
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off_rounded,
                size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No Student Profile Linked',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Your login is not associated with an enrolled student record in the Madrasa system. Please contact the administrator.',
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
              label: const Text('Check Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 64, color: Colors.redAccent),
            const SizedBox(height: 16),
            Text(
              'Unable to Load Student Data',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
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
              onPressed: _loadDynamicStudentData,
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
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Colors.black87),
        ),
      ],
    );
  }
}
