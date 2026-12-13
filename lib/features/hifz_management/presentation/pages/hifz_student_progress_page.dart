import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/export/id_cert_actions.dart';
import 'package:faiz_ul_kitab/core/export/sanad_pdf.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/hifz_progress.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

/// Phase 6c per-student Hifz progress: current para, target + days
/// remaining, recent ghalti trend, nazra position, para-test
/// history, and (admin/principal) the completion action that stamps
/// students.hifz_completed_at / hifz_sanad_number and prints the
/// sanad certificate.
///
/// Before supabase/phase6c_exams_hifz.sql runs, structured fields are
/// simply absent and the completion action explains the setup step;
/// the rest of the page works from existing records.
class HifzStudentProgressPage extends StatefulWidget {
  final String studentId;
  final String rollNumber;
  final String studentName;

  const HifzStudentProgressPage({
    super.key,
    this.studentId = '',
    this.rollNumber = '',
    this.studentName = '',
  });

  @override
  State<HifzStudentProgressPage> createState() =>
      _HifzStudentProgressPageState();
}

class _HifzStudentProgressPageState extends State<HifzStudentProgressPage> {
  final HifzRemoteDataSource _hifzDataSource = HifzRemoteDataSourceImpl();
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _error;
  List<HifzRecord> _records = const [];
  StudentModel? _student;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final lookup =
          widget.studentId.isNotEmpty ? widget.studentId : widget.rollNumber;
      final records = await _hifzDataSource.getHifzRecordsForStudent(lookup);
      StudentModel? student;
      try {
        if (widget.studentId.isNotEmpty) {
          student = await _studentDataSource.getStudentById(widget.studentId);
        }
        if (student == null && widget.rollNumber.isNotEmpty) {
          final all = await _studentDataSource.getStudents();
          for (final s in all) {
            if (s.rollNumber.trim().toLowerCase() ==
                widget.rollNumber.trim().toLowerCase()) {
              student = s;
              break;
            }
          }
        }
      } catch (_) {
        student = null;
      }
      if (!mounted) return;
      setState(() {
        _records = records;
        _student = student;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(e, action: 'load Hifz progress');
        _isLoading = false;
      });
    }
  }

  bool get _canComplete {
    try {
      final state = context.read<AuthBloc>().state;
      return state is AuthenticatedState &&
          (state.user.role == UserRole.admin ||
              state.user.role == UserRole.principal);
    } catch (_) {
      return false;
    }
  }

  String get _displayName {
    if (_student != null && _student!.fullName.isNotEmpty) {
      return _student!.fullName;
    }
    if (widget.studentName.isNotEmpty) return widget.studentName;
    if (_records.isNotEmpty) return _records.first.studentName;
    return 'Student';
  }

  String get _displayRoll {
    if (_student != null && _student!.rollNumber.isNotEmpty) {
      return _student!.rollNumber;
    }
    if (widget.rollNumber.isNotEmpty) return widget.rollNumber;
    if (_records.isNotEmpty) return _records.first.rollNumber;
    return '';
  }

  Future<void> _markCompleted() async {
    final student = _student;
    if (student == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Student record not found; completion cannot be saved.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final result = await showDialog<({DateTime date, String sanad})>(
      context: context,
      builder: (_) => _CompletionDialog(
        studentName: student.fullName,
        rollNumber: student.rollNumber,
        existingDate: student.hifzCompletedAt,
        existingSanad: student.hifzSanadNumber,
      ),
    );
    if (result == null || !mounted) return;
    try {
      await _hifzDataSource.markHifzCompleted(
        studentId: student.id,
        completedAt: result.date,
        sanadNumber: result.sanad,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hifz completion saved / حفظ کی تکمیل محفوظ ہو گئی'),
          backgroundColor: Colors.green,
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(friendlyErrorMessage(e, action: 'save Hifz completion')),
          backgroundColor: Colors.red,
          duration: Duration(seconds: e is Phase6cSetupException ? 10 : 4),
        ),
      );
    }
  }

  Future<void> _printSanad({required bool share}) async {
    final student = _student;
    final completedAt = student?.hifzCompletedAt;
    await printSanad(
      context,
      SanadData(
        studentName: _displayName,
        fatherName: student?.fatherName ?? '',
        rollNumber: _displayRoll,
        completionDate: completedAt ?? DateTime.now(),
        sanadNumber: student?.hifzSanadNumber ??
            suggestSanadNumber(
              rollNumber: _displayRoll,
              completedAt: completedAt ?? DateTime.now(),
            ),
      ),
      share: share,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final target = hifzTargetStatus(_records);
    final trend = ghaltiTrend(_records);
    final nazra = latestNazra(_records);
    final paraTests =
        _records.where((r) => r.recordType == 'para_test').toList();
    final completedAt = _student?.hifzCompletedAt;

    return Scaffold(
      appBar: AppBar(
        title: Text('Hifz Progress / حفظ پیش رفت — $_displayName'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: _load,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _displayName,
                        style: theme.textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text('Roll $_displayRoll'),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          _statCard(
                            'Current Para / موجودہ پارہ',
                            _records.isEmpty
                                ? '—'
                                : '${target.currentPara} / 30',
                          ),
                          _statCard(
                            'Target / ہدف',
                            target.hasTarget
                                ? 'Para ${target.targetPara ?? '—'}'
                                    '${target.parasRemaining != null ? ' (${target.parasRemaining} to go)' : ''}'
                                : 'Not set',
                          ),
                          _statCard(
                            'Days Remaining / باقی دن',
                            target.daysRemaining == null
                                ? '—'
                                : target.isOverdue
                                    ? '${-target.daysRemaining!} overdue'
                                    : '${target.daysRemaining}',
                            color: target.isOverdue ? Colors.red : null,
                          ),
                          _statCard(
                            'Avg Ghalti / اوسط غلطیاں',
                            trend.average == null
                                ? '—'
                                : trend.average!.toStringAsFixed(1),
                          ),
                          _statCard(
                            'Nazra / ناظرہ',
                            nazra == null
                                ? '—'
                                : [
                                    if (nazra.level != null)
                                      nazraLevels[nazra.level] ?? nazra.level!,
                                    if (nazra.para != null)
                                      'Para ${nazra.para}',
                                    if (nazra.page != null)
                                      'Page ${nazra.page}',
                                  ].join(' • '),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      if (completedAt != null) ...[
                        Card(
                          color: Colors.amber.shade50,
                          child: ListTile(
                            leading: const Icon(Icons.workspace_premium_rounded,
                                color: Colors.amber),
                            title: const Text(
                                'Hafiz-e-Quran — Completed / حافظ القرآن'),
                            subtitle: Text(
                              'Completed: ${_dateText(completedAt)}'
                              '${_student?.hifzSanadNumber != null ? '\nSanad No: ${_student!.hifzSanadNumber}' : ''}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.print_rounded),
                                  tooltip: 'Print sanad',
                                  onPressed: () => _printSanad(share: false),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.share_rounded),
                                  tooltip: 'Share sanad',
                                  onPressed: () => _printSanad(share: true),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_canComplete)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              onPressed: _markCompleted,
                              icon: const Icon(Icons.workspace_premium_rounded),
                              label: Text(completedAt == null
                                  ? 'Mark Hifz Completed / تکمیل درج کریں'
                                  : 'Update Completion / تکمیل ترمیم'),
                            ),
                            if (completedAt == null)
                              OutlinedButton.icon(
                                onPressed: () => _printSanad(share: false),
                                icon: const Icon(Icons.print_rounded),
                                label: const Text('Print Sanad / سند'),
                              ),
                          ],
                        ),
                      const SizedBox(height: 24),
                      Text('Ghalti Trend / غلطیوں کا رجحان',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (trend.entries.isEmpty)
                        const Text(
                            'No ghalti counts recorded yet. / ابھی غلطیاں درج نہیں۔')
                      else ...[
                        if (trend.direction != null)
                          Text(
                            'Trend: ${trend.direction} '
                            '(average ${trend.average!.toStringAsFixed(1)} '
                            'over last ${trend.entries.length} records)',
                          ),
                        const SizedBox(height: 8),
                        for (final entry in trend.entries)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(_dateText(entry.date)),
                            trailing: Text('${entry.count} ghalti',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                          ),
                      ],
                      const SizedBox(height: 24),
                      Text('Recent Records / حالیہ ریکارڈ',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (_records.isEmpty)
                        const Text('No Hifz records yet.')
                      else
                        for (final record in _records.take(15))
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              title: Text(
                                '${_dateText(record.recordDate)} • '
                                'Para ${record.currentPara}'
                                '${record.recordType == 'para_test' ? ' • Para Test' : ''}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text([
                                'Sabaq: ${record.sabaq}',
                                if (record.sabaqSurah != null)
                                  '${record.sabaqSurah}'
                                      '${record.sabaqAyahFrom != null ? ' : ${record.sabaqAyahFrom}-${record.sabaqAyahTo ?? ''}' : ''}',
                                if (record.ghaltiCount != null)
                                  'Ghalti: ${record.ghaltiCount}',
                                if (record.sabaqGrade != null)
                                  'Sabaq grade: ${record.sabaqGrade}',
                              ].join('\n')),
                            ),
                          ),
                      if (paraTests.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text('Para Tests / پارہ ٹیسٹ (${paraTests.length})',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        for (final record in paraTests.take(10))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                                '${_dateText(record.recordDate)} — Para ${record.currentPara}'),
                            trailing: Text(record.grade.name),
                          ),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _statCard(String label, String value, {Color? color}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _dateText(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

class _CompletionDialog extends StatefulWidget {
  final String studentName;
  final String rollNumber;
  final DateTime? existingDate;
  final String? existingSanad;

  const _CompletionDialog({
    required this.studentName,
    required this.rollNumber,
    this.existingDate,
    this.existingSanad,
  });

  @override
  State<_CompletionDialog> createState() => _CompletionDialogState();
}

class _CompletionDialogState extends State<_CompletionDialog> {
  late DateTime _date;
  late final TextEditingController _sanad;

  @override
  void initState() {
    super.initState();
    _date = widget.existingDate ?? DateTime.now();
    _sanad = TextEditingController(
      text: widget.existingSanad ??
          suggestSanadNumber(rollNumber: widget.rollNumber, completedAt: _date),
    );
  }

  @override
  void dispose() {
    _sanad.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mark Hifz Completed / تکمیل حفظ'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${widget.studentName} (Roll ${widget.rollNumber})'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                    'Completion Date: ${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
                icon: const Icon(Icons.calendar_today_rounded, size: 16),
                label: const Text('Change'),
              ),
            ],
          ),
          TextFormField(
            controller: _sanad,
            decoration:
                const InputDecoration(labelText: 'Sanad Number / سند نمبر'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_sanad.text.trim().isEmpty) return;
            Navigator.of(context).pop((date: _date, sanad: _sanad.text.trim()));
          },
          child: const Text('Save / محفوظ کریں'),
        ),
      ],
    );
  }
}
