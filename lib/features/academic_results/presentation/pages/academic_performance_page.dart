import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/export/report_card_pdf.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/datasources/results_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';

class AcademicPerformancePage extends StatefulWidget {
  final String? studentId;
  final StudentModel? initialStudent;
  final String? studentRollNumberOverride;
  final String? studentNameOverride;
  final ResultsRemoteDataSource? resultsDataSource;
  final StudentRemoteDataSource? studentDataSource;
  final AttendanceRemoteDataSource? attendanceDataSource;
  final HifzRemoteDataSource? hifzDataSource;

  const AcademicPerformancePage({
    super.key,
    this.studentId,
    this.initialStudent,
    this.studentRollNumberOverride,
    this.studentNameOverride,
    this.resultsDataSource,
    this.studentDataSource,
    this.attendanceDataSource,
    this.hifzDataSource,
  });

  @override
  State<AcademicPerformancePage> createState() =>
      _AcademicPerformancePageState();
}

class _AcademicPerformancePageState extends State<AcademicPerformancePage> {
  late final ResultsRemoteDataSource _resultsDataSource =
      widget.resultsDataSource ?? ResultsRemoteDataSourceImpl();
  late final StudentRemoteDataSource _studentDataSource =
      widget.studentDataSource ?? StudentRemoteDataSourceImpl();
  late final AttendanceRemoteDataSource _attendanceDataSource =
      widget.attendanceDataSource ?? AttendanceRemoteDataSourceImpl();
  late final HifzRemoteDataSource _hifzDataSource =
      widget.hifzDataSource ?? HifzRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  List<ExamResultModel> _results = [];
  String _displayName = 'Student Performance';
  String _department = 'No Department';
  String _attendanceRate = 'No Records';
  String _hifzStatus = 'No Records';

  @override
  void initState() {
    super.initState();
    _loadPerformance();
  }

  Future<void> _loadPerformance() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      StudentModel? student = widget.initialStudent;

      if (student == null &&
          widget.studentId != null &&
          widget.studentId!.isNotEmpty) {
        student = await _studentDataSource.getStudentById(widget.studentId!);
      } else if (student == null &&
          widget.studentRollNumberOverride != null &&
          widget.studentRollNumberOverride!.isNotEmpty) {
        student = await _studentDataSource
            .getStudentById(widget.studentRollNumberOverride!);
      } else if (student == null) {
        try {
          final authState = context.read<AuthBloc>().state;
          if (authState is AuthenticatedState) {
            student =
                await _studentDataSource.getStudentByUserId(authState.user.id);
            student ??= await _studentDataSource
                .getStudentByEmail(authState.user.email);
          }
        } catch (_) {}
      }

      if (student == null) {
        if (widget.studentRollNumberOverride != null &&
            widget.studentRollNumberOverride!.isNotEmpty) {
          final roll = widget.studentRollNumberOverride!;
          final resultsList =
              await _resultsDataSource.getResultsForStudent(roll);
          if (mounted) {
            setState(() {
              _displayName = widget.studentNameOverride ?? 'Roll # $roll';
              _department = 'No Records';
              _attendanceRate = 'No Records';
              _hifzStatus = 'No Records';
              _results = resultsList;
              _isLoading = false;
            });
          }
          return;
        }

        if (mounted) {
          setState(() {
            _displayName = widget.studentNameOverride ?? 'No Student Selected';
            _department = 'No Records';
            _attendanceRate = 'No Records';
            _hifzStatus = 'No Records';
            _results = [];
            _isLoading = false;
          });
        }
        return;
      }

      _displayName = '${student.fullName} (${student.rollNumber})';
      _department = student.gradeOrDepartment;

      final resultsList =
          await _resultsDataSource.getResultsForStudent(student.rollNumber);

      // Attendance strictly for this student
      String resolvedAttendance = 'No Records';
      final attendanceList =
          await _attendanceDataSource.getDailyRoster(DateTime.now());
      final studentAttendance = attendanceList
          .where((a) =>
              a.personId == student!.id ||
              a.rollOrEmployeeNumber == student.rollNumber)
          .toList();
      if (studentAttendance.isNotEmpty) {
        final presentCount =
            studentAttendance.where((a) => a.status.name == 'present').length;
        final pct = (presentCount / studentAttendance.length) * 100;
        resolvedAttendance = '${pct.toStringAsFixed(1)}%';
      }

      // Hifz strictly for this student
      String resolvedHifz = 'No Records';
      final hifzList = await _hifzDataSource.getHifzRecords();
      final studentHifz = hifzList
          .where((h) =>
              h.studentId == student!.id || h.rollNumber == student.rollNumber)
          .toList();
      if (studentHifz.isNotEmpty) {
        resolvedHifz =
            '${studentHifz.first.sabaq} (${studentHifz.first.grade.toString().split('.').last.toUpperCase()})';
      }

      if (mounted) {
        setState(() {
          _attendanceRate = resolvedAttendance;
          _hifzStatus = resolvedHifz;
          _results = resultsList;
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    double totalMax = 0;
    double totalObt = 0;
    for (final r in _results) {
      totalMax += r.totalMarks;
      totalObt += r.obtainedMarks;
    }
    final hasResults = _results.isNotEmpty && totalMax > 0;
    final overallPercentage = hasResults ? (totalObt / totalMax) * 100 : 0.0;
    final overallGrade = !hasResults
        ? 'N/A'
        : (overallPercentage >= 90
            ? 'A+'
            : (overallPercentage >= 80
                ? 'A'
                : (overallPercentage >= 70 ? 'B' : 'C')));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Academic Performance / تعلیمی کارکردگی'),
        actions: [
          if (_results.isNotEmpty)
            PrintShareMenu(
              tooltip: 'Print / share report card',
              onPrint: () => printReportCard(
                context,
                ReportCardStudent(
                  name: _results.first.studentName,
                  rollNumber: _results.first.rollNumber,
                  department: _results.first.department.isNotEmpty
                      ? _results.first.department
                      : _department,
                ),
                _results,
              ),
              onShare: () => shareReportCard(
                context,
                ReportCardStudent(
                  name: _results.first.studentName,
                  rollNumber: _results.first.rollNumber,
                  department: _results.first.department.isNotEmpty
                      ? _results.first.department
                      : _department,
                ),
                _results,
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadPerformance,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(
                  message: _errorMessage!, onRetry: _loadPerformance)
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PortalHeroHeader(
                        title: _displayName,
                        subtitle: 'Comprehensive Madrasa & Academic Scorecard',
                        roleBadge: 'PERFORMANCE / مجموعی رپورٹ',
                        icon: Icons.insights_rounded,
                      ),
                      const SizedBox(height: 20),

                      // Composite 4-Metric Grid
                      Text(
                        'Core Evaluation Metrics / بنیادی اشاریے',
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
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            childAspectRatio: isWide ? 1.5 : 1.3,
                            children: [
                              _buildMetricCard(
                                'Overall Grade',
                                overallGrade,
                                hasResults
                                    ? 'Score: ${overallPercentage.toStringAsFixed(1)}%'
                                    : 'No Records Available',
                                Icons.workspace_premium_rounded,
                                AppColors.primary,
                              ),
                              _buildMetricCard(
                                'Exam Aggregate',
                                hasResults
                                    ? '${totalObt.toStringAsFixed(0)} / ${totalMax.toStringAsFixed(0)}'
                                    : 'No Records',
                                'Total Marks',
                                Icons.grade_rounded,
                                Colors.purple,
                              ),
                              _buildMetricCard(
                                  'Attendance',
                                  _attendanceRate,
                                  'Student Rate',
                                  Icons.fact_check_rounded,
                                  Colors.teal),
                              _buildMetricCard(
                                  'Hifz / Daur',
                                  _hifzStatus,
                                  _department,
                                  Icons.menu_book_rounded,
                                  Colors.amber.shade900),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 24),

                      // Subject Breakdown
                      Text(
                        'Subject Marks Breakdown / مضامین کے تفصیلی نمبرات',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      if (_results.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(24.0),
                            child: Center(
                                child:
                                    Text('No examination records available.')),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _results.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = _results[index];
                            final pct = item.percentage;
                            return Card(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              elevation: 1,
                              child: Padding(
                                padding: const EdgeInsets.all(14.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          item.subject,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.primary
                                                .withOpacity(0.12),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'Grade ${item.grade}',
                                            style: const TextStyle(
                                                color: AppColors.primary,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Obtained: ${item.obtainedMarks.toStringAsFixed(0)} / ${item.totalMarks.toStringAsFixed(0)}',
                                          style: TextStyle(
                                              color: Colors.grey.shade700,
                                              fontSize: 13),
                                        ),
                                        Text(
                                          '${pct.toStringAsFixed(1)}%',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    LinearProgressIndicator(
                                      value: item.totalMarks > 0
                                          ? item.obtainedMarks / item.totalMarks
                                          : 0,
                                      backgroundColor: Colors.grey.shade200,
                                      color: pct >= 80
                                          ? Colors.green
                                          : (pct >= 60
                                              ? Colors.orange
                                              : Colors.red),
                                      borderRadius: BorderRadius.circular(4),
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

  Widget _buildMetricCard(
      String title, String value, String subtitle, IconData icon, Color color) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1.5,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 15, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              subtitle,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 10),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
