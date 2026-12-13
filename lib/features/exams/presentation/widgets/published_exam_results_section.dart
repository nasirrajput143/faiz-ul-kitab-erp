import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/features/exams/data/datasources/exams_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/exams/domain/exam.dart';

/// Phase 6c portal section: PUBLISHED exam results (new exam_marks)
/// for one student, grouped by exam with subject rows and overall
/// percentage/grade through the configured grading scale.
///
/// Self-loading and self-hiding: before phase6c_exams_hifz.sql runs,
/// when nothing is published, or on any load error it renders nothing,
/// so legacy portal/results screens keep working unchanged. RLS
/// fences parent/student to their linked child + published exams;
/// the datasource additionally filters to published client-side.
class PublishedExamResultsSection extends StatefulWidget {
  final String rollNumber;
  final String? studentId;
  final ExamsRemoteDataSource? dataSource;

  const PublishedExamResultsSection({
    super.key,
    required this.rollNumber,
    this.studentId,
    this.dataSource,
  });

  @override
  State<PublishedExamResultsSection> createState() =>
      _PublishedExamResultsSectionState();
}

class _PublishedExamResultsSectionState
    extends State<PublishedExamResultsSection> {
  late final ExamsRemoteDataSource _dataSource =
      widget.dataSource ?? ExamsRemoteDataSourceImpl();

  List<Exam> _exams = const [];
  List<ExamSubject> _subjects = const [];
  List<ExamMark> _marks = const [];
  GradingScale _scale = GradingScale.defaultScale;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PublishedExamResultsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rollNumber != widget.rollNumber ||
        oldWidget.studentId != widget.studentId) {
      // Hide the previous child's results while the new ones load.
      setState(() {
        _loaded = false;
        _exams = const [];
        _marks = const [];
      });
      _load();
    }
  }

  Future<void> _load() async {
    if (widget.rollNumber.trim().isEmpty && (widget.studentId ?? '').isEmpty) {
      return;
    }
    try {
      final result = await _dataSource.getPublishedResultsForStudent(
        rollNumber: widget.rollNumber,
        studentId: widget.studentId,
      );
      final scale = await _dataSource.getGradingScale();
      if (!mounted) return;
      setState(() {
        _exams = result.exams;
        _subjects = result.subjects;
        _marks = result.marks;
        _scale = scale;
        _loaded = true;
      });
    } catch (_) {
      // Pre-SQL setup pending or offline: hide the section; legacy
      // results above/below remain the source of truth.
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _exams.isEmpty || _marks.isEmpty) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Text(
          'Published Exam Results / شائع شدہ امتحانی نتائج',
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        for (final exam in _exams) _buildExamCard(context, exam),
      ],
    );
  }

  Widget _buildExamCard(BuildContext context, Exam exam) {
    final subjects = _subjects.where((s) => s.examId == exam.id).toList();
    final marksBySubject = {
      for (final m in _marks.where((m) => m.examId == exam.id))
        m.examSubjectId: m,
    };
    final total = subjects.fold<double>(0, (sum, s) => sum + s.totalMarks);
    final obtained = subjects.fold<double>(
        0, (sum, s) => sum + (marksBySubject[s.id]?.countedMarks ?? 0));
    final percentage = total > 0 ? (obtained / total) * 100 : 0.0;
    final isPass = subjects.isNotEmpty &&
        subjects.every((s) => markIsPass(marksBySubject[s.id], s));

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    exam.displayTitle,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                Chip(
                  label: Text(isPass ? 'Pass / کامیاب' : 'Fail / ناکام'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final subject in subjects)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(child: Text(subject.subjectName)),
                    Text(
                      marksBySubject[subject.id]?.isAbsent ?? false
                          ? 'Absent / غیر حاضر'
                          : '${_fmt(marksBySubject[subject.id]?.countedMarks ?? 0)}'
                              ' / ${_fmt(subject.totalMarks)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 72,
                      child: Text(
                        marksBySubject[subject.id]?.isAbsent ?? false
                            ? '—'
                            : '${markPercentage(marksBySubject[subject.id], subject).toStringAsFixed(1)}%'
                                '  ${_scale.gradeFor(markPercentage(marksBySubject[subject.id], subject))}',
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total: ${_fmt(obtained)} / ${_fmt(total)}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(
                  '${percentage.toStringAsFixed(1)}%  •  Grade ${_scale.gradeFor(percentage)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _fmt(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';
}
