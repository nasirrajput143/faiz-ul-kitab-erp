import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/export/report_card_pdf.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/features/exams/presentation/widgets/published_exam_results_section.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/confirm_delete_dialog.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/datasources/results_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';

class AcademicResultsPage extends StatefulWidget {
  final String? studentRollNumber;
  final String? studentName;

  const AcademicResultsPage({
    super.key,
    this.studentRollNumber,
    this.studentName,
  });

  @override
  State<AcademicResultsPage> createState() => _AcademicResultsPageState();
}

class _AcademicResultsPageState extends State<AcademicResultsPage> {
  final ResultsRemoteDataSource _resultsDataSource =
      ResultsRemoteDataSourceImpl();
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  List<ExamResultModel> _results = [];
  String _displayName = '';
  String _displayRoll = '';
  bool _canDelete = false;
  bool _identityUnresolved = false;

  @override
  void initState() {
    super.initState();
    _loadResults();
  }

  Future<void> _loadResults() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _identityUnresolved = false;
    });

    try {
      // Delete is admin/principal only (matches the RLS delete policy).
      final roleState = context.read<AuthBloc>().state;
      _canDelete = roleState is AuthenticatedState &&
          (roleState.user.role.name == 'admin' ||
              roleState.user.role.name == 'principal');

      String targetRoll = widget.studentRollNumber ?? '';
      String targetName = widget.studentName ?? '';

      if (targetRoll.isEmpty) {
        final authState = context.read<AuthBloc>().state;
        if (authState is AuthenticatedState) {
          var student =
              await _studentDataSource.getStudentByUserId(authState.user.id);
          student ??=
              await _studentDataSource.getStudentByEmail(authState.user.email);
          if (student != null) {
            targetRoll = student.rollNumber;
            targetName = student.fullName;
          }
        }
      }

      // Never substitute another student's roll number/name: if we
      // cannot tell whose results these are, show an honest empty
      // state instead of someone else's report card.
      if (targetRoll.isEmpty) {
        if (mounted) {
          setState(() {
            _results = [];
            _displayName = '';
            _displayRoll = '';
            _identityUnresolved = true;
            _isLoading = false;
          });
        }
        return;
      }

      _displayName = targetName;
      _displayRoll = targetRoll;

      final results = await _resultsDataSource.getResultsForStudent(targetRoll);

      if (mounted) {
        setState(() {
          _results = results;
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

  Future<void> _deleteResult(ExamResultModel result) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete Result?',
      message:
          'The ${result.subject} result (${result.examTitle}) for ${result.studentName} will be permanently deleted.',
    );
    if (!confirmed || !mounted) return;
    try {
      await _resultsDataSource.deleteResult(result.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Result deleted.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadResults();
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Academic Results / امتحانی نتائج'),
        actions: [
          if (_results.isNotEmpty)
            PrintShareMenu(
              tooltip: 'Print / share report card',
              onPrint: () => printReportCard(
                context,
                ReportCardStudent(
                  name: _displayName.isNotEmpty
                      ? _displayName
                      : _results.first.studentName,
                  rollNumber: _displayRoll.isNotEmpty
                      ? _displayRoll
                      : _results.first.rollNumber,
                  department: _results.first.department,
                ),
                _results,
              ),
              onShare: () => shareReportCard(
                context,
                ReportCardStudent(
                  name: _displayName.isNotEmpty
                      ? _displayName
                      : _results.first.studentName,
                  rollNumber: _displayRoll.isNotEmpty
                      ? _displayRoll
                      : _results.first.rollNumber,
                  department: _results.first.department,
                ),
                _results,
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadResults,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(message: _errorMessage!, onRetry: _loadResults)
              : _results.isEmpty
                  ? _buildEmptyState(context)
                  : _buildResultsView(context, theme),
    );
  }

  Widget _buildResultsView(BuildContext context, ThemeData theme) {
    final totalObtained =
        _results.fold<double>(0, (sum, r) => sum + r.obtainedMarks);
    final totalMax = _results.fold<double>(0, (sum, r) => sum + r.totalMarks);
    final overallPercentage =
        totalMax > 0 ? (totalObtained / totalMax) * 100 : 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PortalHeroHeader(
            title: _displayName,
            subtitle: 'Roll No: $_displayRoll • Exam Report',
            roleBadge: 'ACADEMIC TRANSCRIPT / نتیجہ نامہ',
            icon: Icons.grade_rounded,
          ),
          const SizedBox(height: 20),

          // Composite Overview Card
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
            color: AppColors.primaryDark,
            child: Padding(
              padding: const EdgeInsets.all(18.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildSummaryItem(
                      'Total Marks',
                      '${totalObtained.toInt()} / ${totalMax.toInt()}',
                      AppColors.accent),
                  Container(width: 1, height: 40, color: Colors.white24),
                  _buildSummaryItem('Percentage',
                      '${overallPercentage.toStringAsFixed(1)}%', Colors.white),
                  Container(width: 1, height: 40, color: Colors.white24),
                  _buildSummaryItem('Overall Grade',
                      gradeForPercentage(overallPercentage), AppColors.accent),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 4-Tile Academic Actions Matrix
          Text(
            'Academic Evaluation & Analytics / امتحانی جائزہ',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          PortalShortcutGrid(
            items: [
              ShortcutItem(
                label: 'Exam Results',
                urduLabel: 'امتحانی نتائج',
                icon: Icons.grade_rounded,
                color: AppColors.primary,
                onTap: _loadResults,
              ),
              ShortcutItem(
                label: 'Performance',
                urduLabel: 'کارکردگی تجزیہ',
                icon: Icons.insights_rounded,
                color: AppColors.accent,
                onTap: () => context.pushNamed(RouteNames.academicPerformance),
              ),
              ShortcutItem(
                label: 'Grade Summary',
                urduLabel: 'گریڈ سمری',
                icon: Icons.pie_chart_rounded,
                color: Colors.indigo.shade600,
                onTap: () => context.pushNamed(RouteNames.academicPerformance),
              ),
              ShortcutItem(
                label: 'Result Reports',
                urduLabel: 'امتحانی رپورٹس',
                icon: Icons.print_rounded,
                color: Colors.teal.shade700,
                onTap: () => context.pushNamed(RouteNames.reportsOverview),
              ),
            ],
          ),
          const SizedBox(height: 24),

          Text(
            'Subject-wise Performance / مضامین کی کارکردگی',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _results.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final result = _results[index];
              return Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              result.subject,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Grade: ${result.grade}',
                              style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (_canDelete)
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.red,
                              ),
                              tooltip: 'Delete result',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _deleteResult(result),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Exam: ${result.examTitle}',
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: result.totalMarks > 0
                            ? (result.obtainedMarks / result.totalMarks)
                            : 0,
                        backgroundColor: Colors.grey.shade200,
                        color: AppColors.primaryLight,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Obtained: ${result.obtainedMarks.toInt()} / ${result.totalMarks.toInt()}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${result.percentage.toStringAsFixed(1)}%',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary),
                          ),
                        ],
                      ),
                      if (result.teacherRemarks.isNotEmpty) ...[
                        const Divider(height: 20),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.comment_rounded,
                                size: 16, color: AppColors.accent),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                result.teacherRemarks,
                                style: TextStyle(
                                    color: Colors.grey.shade800, fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          // Phase 6c: published exams (new system) below legacy rows.
          PublishedExamResultsSection(rollNumber: _displayRoll),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color valueColor) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
              color: valueColor, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
            const Icon(Icons.assignment_turned_in_rounded,
                size: 64, color: AppColors.accent),
            const SizedBox(height: 16),
            Text(
              _identityUnresolved
                  ? 'No Student Linked / کوئی طالب علم منسلک نہیں'
                  : 'No Results Available / کوئی نتیجہ دستیاب نہیں',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _identityUnresolved
                  ? 'Your account is not linked to a student record, so no '
                      'results can be shown. Please contact the madrasa '
                      'office. / آپ کا اکاؤنٹ کسی طالب علم کے ریکارڈ سے '
                      'منسلک نہیں، اس لیے نتائج نہیں دکھائے جا سکتے۔ '
                      'براہ کرم دفتر سے رابطہ کریں۔'
                  : 'Examination results for this student have not been published yet.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadResults,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh'),
            ),
            if (!_identityUnresolved && _displayRoll.isNotEmpty)
              PublishedExamResultsSection(rollNumber: _displayRoll),
        ],
      ),
    );
  }
}
