import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/export/report_card_pdf.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/exams/data/datasources/exams_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/exams/domain/exam.dart';
import 'package:faiz_ul_kitab/features/exams/presentation/widgets/exam_widgets.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/structure_management/data/datasources/structure_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/structure_management/domain/entities/structure.dart';

/// Phase 6c Exams: list/create/edit/publish exams, set up subjects
/// per class, enter marks in a grid, and view/print result sheets
/// with positions — all through the one configurable grading scale.
///
/// Before supabase/phase6c_exams_hifz.sql runs, the page shows the
/// Urdu setup state naming that file; legacy results pages are
/// unaffected. Roles: admin/principal manage, teacher enters marks,
/// accountant reads (RLS enforces the same server-side).
class ExamsPage extends StatefulWidget {
  final ExamsRemoteDataSource? dataSource;

  const ExamsPage({super.key, this.dataSource});

  @override
  State<ExamsPage> createState() => _ExamsPageState();
}

class _ExamsPageState extends State<ExamsPage> {
  late final ExamsRemoteDataSource _dataSource =
      widget.dataSource ?? ExamsRemoteDataSourceImpl();

  bool _isLoading = true;
  bool _setupMissing = false;
  String? _error;
  List<Exam> _exams = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _setupMissing = false;
    });
    try {
      final exams = await _dataSource.getExams();
      if (!mounted) return;
      setState(() {
        _exams = exams;
        _isLoading = false;
      });
    } on Phase6cSetupException {
      if (!mounted) return;
      setState(() {
        _setupMissing = true;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _createOrEditExam([Exam? existing]) async {
    final saved = await showDialog<Exam>(
      context: context,
      builder: (_) => _ExamFormDialog(existing: existing),
    );
    if (saved == null || !mounted) return;
    try {
      if (existing == null) {
        await _dataSource.createExam(saved);
      } else {
        await _dataSource.updateExam(saved);
      }
      if (!mounted) return;
      showExamSuccessSnackBar(context, 'Exam saved / امتحان محفوظ ہو گیا');
      await _load();
    } catch (e) {
      if (mounted) showExamErrorSnackBar(context, e, action: 'save the exam');
    }
  }

  Future<void> _togglePublished(Exam exam, bool published) async {
    try {
      await _dataSource.setExamPublished(exam.id, published);
      if (!mounted) return;
      showExamSuccessSnackBar(
        context,
        published
            ? 'Results published — parents/students can now see them / '
                'نتائج شائع ہو گئے'
            : 'Exam unpublished — hidden from parents/students / '
                'امتحان غیر شائع کر دیا گیا',
      );
      await _load();
    } catch (e) {
      if (mounted) {
        showExamErrorSnackBar(context, e, action: 'publish the exam');
      }
    }
  }

  Future<void> _deleteExam(Exam exam) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Exam? / امتحان حذف کریں؟'),
        content: Text('"${exam.name}" will be deleted with its subjects. '
            'Exams with entered marks cannot be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _dataSource.deleteExam(exam.id);
      if (!mounted) return;
      showExamSuccessSnackBar(context, 'Exam deleted / امتحان حذف ہو گیا');
      await _load();
    } catch (e) {
      if (mounted) {
        showExamErrorSnackBar(context, e, action: 'delete the exam');
      }
    }
  }

  Future<void> _editGradingScale() async {
    GradingScale current;
    try {
      current = await _dataSource.getGradingScale();
    } catch (_) {
      current = GradingScale.defaultScale;
    }
    if (!mounted) return;
    final updated = await showDialog<GradingScale>(
      context: context,
      builder: (_) => _GradingScaleDialog(current: current),
    );
    if (updated == null || !mounted) return;
    try {
      await _dataSource.saveGradingScale(updated);
      if (!mounted) return;
      showExamSuccessSnackBar(
          context, 'Grading scale saved / گریڈنگ اسکیل محفوظ ہو گیا');
    } catch (e) {
      if (mounted) {
        showExamErrorSnackBar(context, e, action: 'save the grading scale');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = canManageExams(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Exams / امتحانات'),
        actions: [
          if (canManage && !_setupMissing)
            IconButton(
              icon: const Icon(Icons.grading_rounded),
              tooltip: 'Grading Scale / گریڈنگ اسکیل',
              onPressed: _editGradingScale,
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: canManage && !_setupMissing
          ? FloatingActionButton.extended(
              onPressed: () => _createOrEditExam(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('New Exam / نیا امتحان'),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _setupMissing
              ? Phase6cSetupState(onRetry: _load)
              : _error != null
                  ? AppErrorWidget(message: _error!, onRetry: _load)
                  : _exams.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No exams yet. Create the first exam to set '
                              'up subjects and enter marks.\n'
                              'ابھی کوئی امتحان نہیں ہے۔',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _exams.length,
                            itemBuilder: (context, index) =>
                                _buildExamCard(_exams[index], canManage),
                          ),
                        ),
    );
  }

  Widget _buildExamCard(Exam exam, bool canManage) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(
          exam.isPublished ? Icons.publish_rounded : Icons.assignment_outlined,
          color: exam.isPublished ? Colors.green : Colors.grey,
        ),
        title: Text(exam.name,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text([
          if (exam.term.isNotEmpty) exam.term,
          if (exam.academicYear.isNotEmpty) exam.academicYear,
          if (exam.startDate != null || exam.endDate != null)
            '${examDateText(exam.startDate)} → ${examDateText(exam.endDate)}',
          exam.isPublished
              ? 'Published / شائع شدہ'
              : 'Not published / غیر شائع',
        ].join(' • ')),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canManage)
              Switch(
                value: exam.isPublished,
                onChanged: (value) => _togglePublished(exam, value),
              ),
            if (canManage)
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') _createOrEditExam(exam);
                  if (value == 'delete') _deleteExam(exam);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit / ترمیم')),
                  PopupMenuItem(value: 'delete', child: Text('Delete / حذف')),
                ],
              ),
          ],
        ),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ExamDetailPage(
                exam: exam,
                dataSource: _dataSource,
              ),
            ),
          );
          if (mounted) _load();
        },
      ),
    );
  }
}

/// Create/edit exam dialog (name/term/year/dates).
class _ExamFormDialog extends StatefulWidget {
  final Exam? existing;

  const _ExamFormDialog({this.existing});

  @override
  State<_ExamFormDialog> createState() => _ExamFormDialogState();
}

class _ExamFormDialogState extends State<_ExamFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _term;
  late final TextEditingController _year;
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _term = TextEditingController(text: e?.term ?? '');
    _year = TextEditingController(text: e?.academicYear ?? '');
    _startDate = e?.startDate;
    _endDate = e?.endDate;
  }

  @override
  void dispose() {
    _name.dispose();
    _term.dispose();
    _year.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isStart ? _startDate : _endDate) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
      } else {
        _endDate = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit Exam / ترمیم' : 'New Exam / نیا امتحان'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                    labelText: 'Exam Name / امتحان کا نام *'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Exam name is required'
                    : null,
              ),
              TextFormField(
                controller: _term,
                decoration: const InputDecoration(
                    labelText: 'Term / سہ ماہی (e.g. First Term)'),
              ),
              TextFormField(
                controller: _year,
                decoration: const InputDecoration(
                    labelText: 'Academic Year / تعلیمی سال'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(true),
                      icon: const Icon(Icons.calendar_today_rounded, size: 16),
                      label: Text('Start: ${examDateText(_startDate)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(false),
                      icon: const Icon(Icons.calendar_today_rounded, size: 16),
                      label: Text('End: ${examDateText(_endDate)}'),
                    ),
                  ),
                ],
              ),
              if (_startDate != null &&
                  _endDate != null &&
                  _endDate!.isBefore(_startDate!))
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'End date is before start date / اختتامی تاریخ آغاز سے پہلے ہے',
                    style: TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final base = widget.existing ?? const Exam(id: '', name: '');
            Navigator.of(context).pop(Exam(
              id: base.id,
              name: _name.text.trim(),
              term: _term.text.trim(),
              academicYear: _year.text.trim(),
              startDate: _startDate,
              endDate: _endDate,
              isPublished: base.isPublished,
            ));
          },
          child: const Text('Save / محفوظ کریں'),
        ),
      ],
    );
  }
}

/// Grading scale thresholds editor (admin/principal). F is the floor.
class _GradingScaleDialog extends StatefulWidget {
  final GradingScale current;

  const _GradingScaleDialog({required this.current});

  @override
  State<_GradingScaleDialog> createState() => _GradingScaleDialogState();
}

class _GradingScaleDialogState extends State<_GradingScaleDialog> {
  final Map<String, TextEditingController> _controllers = {};
  String? _error;

  static const _editableGrades = ['A+', 'A', 'B', 'C', 'D'];

  @override
  void initState() {
    super.initState();
    for (final grade in _editableGrades) {
      final threshold = widget.current.thresholdFor(grade) ??
          GradingScale.defaultScale.thresholdFor(grade) ??
          0;
      _controllers[grade] = TextEditingController(text: examNumText(threshold));
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final thresholds = <String, double>{};
    for (final grade in _editableGrades) {
      final value = double.tryParse(_controllers[grade]!.text.trim());
      if (value == null) {
        setState(() => _error = 'Enter a number for grade $grade.');
        return;
      }
      thresholds[grade] = value;
    }
    final scale = GradingScale([
      for (final grade in _editableGrades) GradeBand(grade, thresholds[grade]!),
      const GradeBand('F', 0),
    ]);
    final problems = scale.validate();
    if (problems.isNotEmpty) {
      setState(() => _error = problems.join('\n'));
      return;
    }
    Navigator.of(context).pop(scale);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Grading Scale / گریڈنگ اسکیل'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Minimum percentage for each grade. This one scale is '
              'used on every results screen and report card.\n'
              'ہر گریڈ کے لیے کم از کم فیصد۔',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            for (final grade in _editableGrades)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: _controllers[grade],
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Grade $grade — minimum %',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            const Text('Grade F — below D (floor)',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!,
                  style: const TextStyle(color: Colors.red, fontSize: 12)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _save,
          child: const Text('Save / محفوظ کریں'),
        ),
      ],
    );
  }
}

// ===========================================================================
// Exam detail: Subjects | Marks Entry | Results
// ===========================================================================

/// A class choice for subjects/marks/results: structure class when
/// Phase 6a is set up, otherwise the free-text grade name.
class _ClassChoice {
  final String? classId;
  final String name;

  const _ClassChoice({this.classId, required this.name});

  String get key => name.trim().toLowerCase();
}

class ExamDetailPage extends StatefulWidget {
  final Exam exam;
  final ExamsRemoteDataSource? dataSource;

  const ExamDetailPage({super.key, required this.exam, this.dataSource});

  @override
  State<ExamDetailPage> createState() => _ExamDetailPageState();
}

class _ExamDetailPageState extends State<ExamDetailPage> {
  late final ExamsRemoteDataSource _dataSource =
      widget.dataSource ?? ExamsRemoteDataSourceImpl();
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();
  final StructureRemoteDataSource _structureDataSource =
      StructureRemoteDataSourceImpl();
  final AttendanceRemoteDataSource _attendanceDataSource =
      AttendanceRemoteDataSourceImpl();

  bool _isLoading = true;
  bool _setupMissing = false;
  String? _error;
  bool _isSaving = false;

  List<ExamSubject> _subjects = const [];
  List<ExamMark> _marks = const [];
  List<StudentModel> _students = const [];
  StructureSnapshot? _structure;
  GradingScale _scale = GradingScale.defaultScale;

  String? _selectedClassKey;
  String? _selectedSubjectId;

  // Marks-entry grid state, rebuilt when class/subject changes.
  final Map<String, TextEditingController> _markControllers = {};
  final Set<String> _absentRolls = {};
  String? _gridSignature;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _markControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _setupMissing = false;
    });
    try {
      final subjects = await _dataSource.getExamSubjects(widget.exam.id);
      final marks = await _dataSource.getExamMarks(widget.exam.id);
      final scale = await _dataSource.getGradingScale();
      var students = <StudentModel>[];
      try {
        students = await _studentDataSource.getStudents();
      } catch (_) {
        students = const [];
      }
      StructureSnapshot? structure;
      try {
        structure = await _structureDataSource.loadStructure();
      } catch (_) {
        // Phase 6a not set up: class choices fall back to grade text.
        structure = null;
      }
      if (!mounted) return;
      setState(() {
        _subjects = subjects;
        _marks = marks;
        _students = students.where((s) => s.isActive).toList();
        _structure = structure;
        _scale = scale;
        _isLoading = false;
        final choices = _classChoices();
        if (_selectedClassKey == null && choices.isNotEmpty) {
          _selectedClassKey = choices.first.key;
        }
        _syncSubjectSelection();
        _gridSignature = null; // force grid rebuild with fresh marks
      });
    } on Phase6cSetupException {
      if (!mounted) return;
      setState(() {
        _setupMissing = true;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  // --- class / roster helpers -------------------------------------------

  List<_ClassChoice> _classChoices() {
    final byKey = <String, _ClassChoice>{};
    for (final c in _structure?.classes ?? const <SchoolClass>[]) {
      byKey[c.name.trim().toLowerCase()] =
          _ClassChoice(classId: c.id, name: c.name);
    }
    for (final s in _subjects) {
      if (s.className.trim().isNotEmpty) {
        byKey.putIfAbsent(s.className.trim().toLowerCase(),
            () => _ClassChoice(classId: s.classId, name: s.className));
      }
    }
    for (final student in _students) {
      final grade = student.gradeOrDepartment.trim();
      if (grade.isNotEmpty) {
        byKey.putIfAbsent(grade.toLowerCase(), () => _ClassChoice(name: grade));
      }
    }
    final choices = byKey.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return choices;
  }

  _ClassChoice? get _selectedClass {
    for (final choice in _classChoices()) {
      if (choice.key == _selectedClassKey) return choice;
    }
    return null;
  }

  List<ExamSubject> _subjectsForSelectedClass() {
    final choice = _selectedClass;
    if (choice == null) return const [];
    return _subjects.where((s) {
      if (choice.classId != null && s.classId == choice.classId) return true;
      return s.className.trim().toLowerCase() == choice.key;
    }).toList()
      ..sort((a, b) =>
          a.subjectName.toLowerCase().compareTo(b.subjectName.toLowerCase()));
  }

  List<ExamRosterStudent> _rosterForSelectedClass() {
    final choice = _selectedClass;
    if (choice == null) return const [];
    final roster = _students.where((student) {
      if (choice.classId != null && student.classId == choice.classId) {
        return true;
      }
      return student.gradeOrDepartment.trim().toLowerCase() == choice.key;
    }).map((student) {
      final sectionName = _structure?.sectionById(student.sectionId)?.name;
      return ExamRosterStudent(
        studentId: student.id,
        name: student.fullName,
        rollNumber: student.rollNumber,
        sectionName: sectionName,
      );
    }).toList()
      ..sort((a, b) =>
          a.rollNumber.toLowerCase().compareTo(b.rollNumber.toLowerCase()));
    return roster;
  }

  void _syncSubjectSelection() {
    final subjects = _subjectsForSelectedClass();
    if (!subjects.any((s) => s.id == _selectedSubjectId)) {
      _selectedSubjectId = subjects.isEmpty ? null : subjects.first.id;
    }
  }

  ExamSubject? get _selectedSubject {
    for (final s in _subjects) {
      if (s.id == _selectedSubjectId) return s;
    }
    return null;
  }

  // --- subjects tab actions ---------------------------------------------

  Future<void> _addOrEditSubject([ExamSubject? existing]) async {
    final saved = await showDialog<ExamSubject>(
      context: context,
      builder: (_) => _ExamSubjectFormDialog(
        examId: widget.exam.id,
        existing: existing,
        classChoices: _classChoices(),
        structureSubjects: _structure?.subjects ?? const [],
        initialClassKey: _selectedClassKey,
      ),
    );
    if (saved == null || !mounted) return;
    try {
      if (existing == null) {
        await _dataSource.addExamSubject(saved);
      } else {
        await _dataSource.updateExamSubject(saved);
      }
      if (!mounted) return;
      showExamSuccessSnackBar(context, 'Subject saved / مضمون محفوظ ہو گیا');
      await _load();
    } catch (e) {
      if (mounted) {
        showExamErrorSnackBar(context, e, action: 'save the subject');
      }
    }
  }

  /// Bulk-add: every subject assigned to the selected class in the
  /// structure (subject_assignments), or every structure subject when
  /// there are no assignments. Existing exam subjects are skipped.
  Future<void> _bulkAddClassSubjects() async {
    final choice = _selectedClass;
    final structure = _structure;
    if (choice == null || structure == null) {
      showExamErrorSnackBar(
        context,
        Exception('Class structure is not set up yet; add subjects '
            'manually. / کلاسز کی ترتیب موجود نہیں، مضامین دستی طور پر شامل کریں۔'),
      );
      return;
    }
    final assignedSubjectIds = structure.assignments
        .where((a) => a.classId == choice.classId)
        .map((a) => a.subjectId)
        .toSet();
    final candidates = assignedSubjectIds.isEmpty
        ? structure.subjects
        : structure.subjects
            .where((s) => assignedSubjectIds.contains(s.id))
            .toList();
    final existingNames = _subjectsForSelectedClass()
        .map((s) => s.subjectName.trim().toLowerCase())
        .toSet();
    final toAdd = candidates
        .where((s) => !existingNames.contains(s.name.trim().toLowerCase()))
        .toList();
    if (toAdd.isEmpty) {
      showExamSuccessSnackBar(context,
          'All class subjects are already added / تمام مضامین موجود ہیں');
      return;
    }
    setState(() => _isSaving = true);
    var added = 0;
    try {
      for (final subject in toAdd) {
        await _dataSource.addExamSubject(ExamSubject(
          id: '',
          examId: widget.exam.id,
          classId: choice.classId,
          className: choice.name,
          subjectId: subject.id,
          subjectName: subject.name,
        ));
        added++;
      }
      if (!mounted) return;
      showExamSuccessSnackBar(
          context, '$added subjects added / $added مضامین شامل ہو گئے');
      await _load();
    } catch (e) {
      if (mounted) {
        showExamErrorSnackBar(context, e, action: 'add subjects');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteSubject(ExamSubject subject) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Subject? / مضمون حذف کریں؟'),
        content: Text('"${subject.subjectName}" (${subject.className}) will be '
            'removed from this exam. Subjects with entered marks '
            'cannot be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _dataSource.deleteExamSubject(subject.id);
      if (!mounted) return;
      showExamSuccessSnackBar(context, 'Subject deleted / مضمون حذف ہو گیا');
      await _load();
    } catch (e) {
      if (mounted) {
        showExamErrorSnackBar(context, e, action: 'delete the subject');
      }
    }
  }

  // --- marks entry -------------------------------------------------------

  void _ensureGrid() {
    final subject = _selectedSubject;
    final signature = '${_selectedClassKey ?? ''}|${subject?.id ?? ''}';
    if (_gridSignature == signature) return;
    _gridSignature = signature;
    for (final c in _markControllers.values) {
      c.dispose();
    }
    _markControllers.clear();
    _absentRolls.clear();
    if (subject == null) return;
    final existingByRoll = {
      for (final m in _marks.where((m) => m.examSubjectId == subject.id))
        examRollKey(m.rollNumber): m,
    };
    for (final student in _rosterForSelectedClass()) {
      final existing = existingByRoll[examRollKey(student.rollNumber)];
      _markControllers[examRollKey(student.rollNumber)] = TextEditingController(
        text: existing?.obtainedMarks == null
            ? ''
            : examNumText(existing!.obtainedMarks!),
      );
      if (existing?.isAbsent ?? false) {
        _absentRolls.add(examRollKey(student.rollNumber));
      }
    }
  }

  Future<void> _saveMarks() async {
    final subject = _selectedSubject;
    if (subject == null) return;
    final roster = _rosterForSelectedClass();
    final marks = <ExamMark>[];
    for (final student in roster) {
      final key = examRollKey(student.rollNumber);
      final absent = _absentRolls.contains(key);
      final text = _markControllers[key]?.text ?? '';
      final error =
          validateMarksText(text, subject.totalMarks, isAbsent: absent);
      if (error != null) {
        showExamErrorSnackBar(
          context,
          Exception('${student.name} (${student.rollNumber}): $error'),
        );
        return;
      }
      final trimmed = text.trim();
      if (!absent && trimmed.isEmpty) continue; // not entered yet
      marks.add(ExamMark(
        examId: widget.exam.id,
        examSubjectId: subject.id,
        studentId: student.studentId,
        studentName: student.name,
        rollNumber: student.rollNumber,
        obtainedMarks:
            absent ? null : double.tryParse(trimmed.replaceAll(',', '')),
        isAbsent: absent,
      ));
    }
    if (marks.isEmpty) {
      showExamSuccessSnackBar(
          context, 'Nothing to save / محفوظ کرنے کے لیے کچھ نہیں');
      return;
    }
    setState(() => _isSaving = true);
    try {
      await _dataSource.saveExamMarks(marks);
      if (!mounted) return;
      showExamSuccessSnackBar(
          context, 'Marks saved / نمبرات محفوظ ہو گئے (${marks.length})');
      await _load();
    } catch (e) {
      if (mounted) {
        showExamErrorSnackBar(context, e, action: 'save marks');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // --- report card -------------------------------------------------------

  Future<String> _attendanceSummary(ExamRosterStudent student) async {
    final exam = widget.exam;
    if (exam.startDate == null && exam.endDate == null) return '';
    try {
      final records = await _attendanceDataSource.getAttendanceHistory(
        personId: student.studentId,
        type: 'student',
        startDate: exam.startDate,
        endDate: exam.endDate,
      );
      final own = records
          .where((r) =>
              (student.studentId != null && r.personId == student.studentId) ||
              examRollKey(r.rollOrEmployeeNumber) ==
                  examRollKey(student.rollNumber))
          .toList();
      if (own.isEmpty) return '';
      final present = own
          .where((r) => r.status.name == 'present' || r.status.name == 'late')
          .length;
      final pct = (present / own.length) * 100;
      return 'Present $present / ${own.length} days '
          '(${pct.toStringAsFixed(1)}%)';
    } catch (_) {
      return '';
    }
  }

  Future<void> _printReportCard(ResultSheetRow row, List<ExamSubject> subjects,
      {required bool share}) async {
    final attendance = await _attendanceSummary(row.student);
    if (!mounted) return;
    final results = [
      for (final subject in subjects)
        ExamResultModel(
          id: '',
          studentId: row.student.studentId ?? '',
          studentName: row.student.name,
          rollNumber: row.student.rollNumber,
          examTitle: widget.exam.name,
          department: _selectedClass?.name ?? subject.className,
          subject: subject.subjectName,
          totalMarks: subject.totalMarks,
          obtainedMarks: row.marksBySubjectId[subject.id]?.countedMarks ?? 0,
          percentage: markPercentage(row.marksBySubjectId[subject.id], subject),
          grade: _scale.gradeFor(
              markPercentage(row.marksBySubjectId[subject.id], subject)),
          teacherRemarks: row.marksBySubjectId[subject.id]?.remarks ?? '',
          examDate:
              widget.exam.endDate ?? widget.exam.startDate ?? DateTime.now(),
          isAbsent: row.marksBySubjectId[subject.id]?.isAbsent ?? false,
        ),
    ];
    final info = ReportCardExamInfo(
      examName: widget.exam.name,
      term: widget.exam.term,
      academicYear: widget.exam.academicYear,
      position: row.position,
      sectionPosition: row.sectionPosition,
      sectionName: row.student.sectionName ?? '',
      attendanceSummary: attendance,
      isPass: row.isPass,
      gradingScale: _scale,
    );
    final student = ReportCardStudent(
      name: row.student.name,
      rollNumber: row.student.rollNumber,
      department: _selectedClass?.name ?? '',
    );
    if (share) {
      await shareReportCard(context, student, results, examInfo: info);
    } else {
      await printReportCard(context, student, results, examInfo: info);
    }
  }

  // --- build -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final canManage = canManageExams(context);
    final canMarks = canEnterMarks(context);
    return DefaultTabController(
      length: canMarks ? 3 : 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.exam.displayTitle),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh / تروتازہ کریں',
              onPressed: _load,
            ),
          ],
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Subjects / مضامین'),
              if (canMarks) const Tab(text: 'Marks Entry / نمبر اندراج'),
              const Tab(text: 'Results / نتائج'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _setupMissing
                ? Phase6cSetupState(onRetry: _load)
                : _error != null
                    ? AppErrorWidget(message: _error!, onRetry: _load)
                    : TabBarView(
                        children: [
                          _buildSubjectsTab(canManage),
                          if (canMarks) _buildMarksTab(),
                          _buildResultsTab(),
                        ],
                      ),
      ),
    );
  }

  Widget _classPicker() {
    final choices = _classChoices();
    if (choices.isEmpty) {
      return const Text(
        'No classes found. Add students or set up classes first.\n'
        'کوئی کلاس نہیں ملی۔',
      );
    }
    return DropdownButtonFormField<String>(
      value: _selectedClassKey,
      decoration: const InputDecoration(
        labelText: 'Class / کلاس',
        border: OutlineInputBorder(),
        isDense: true,
      ),
      items: [
        for (final choice in choices)
          DropdownMenuItem(value: choice.key, child: Text(choice.name)),
      ],
      onChanged: (value) {
        setState(() {
          _selectedClassKey = value;
          _syncSubjectSelection();
          _gridSignature = null;
        });
      },
    );
  }

  Widget _buildSubjectsTab(bool canManage) {
    final subjects = _subjectsForSelectedClass();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _classPicker(),
          const SizedBox(height: 16),
          if (canManage)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _isSaving ? null : () => _addOrEditSubject(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Subject / مضمون شامل کریں'),
                ),
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _bulkAddClassSubjects,
                  icon: const Icon(Icons.playlist_add_rounded),
                  label: const Text('Add All Class Subjects / تمام مضامین'),
                ),
              ],
            ),
          const SizedBox(height: 16),
          if (subjects.isEmpty)
            const Text(
              'No subjects for this class in this exam yet.\n'
              'اس کلاس کے لیے ابھی کوئی مضمون شامل نہیں۔',
            )
          else
            for (final subject in subjects)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(subject.subjectName,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Total ${examNumText(subject.totalMarks)} • '
                      'Pass ${examNumText(subject.passMarks)} • '
                      '${_marks.where((m) => m.examSubjectId == subject.id).length} marks entered'),
                  trailing: canManage
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_rounded),
                              tooltip: 'Edit / ترمیم',
                              onPressed: () => _addOrEditSubject(subject),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: Colors.red),
                              tooltip: 'Delete / حذف',
                              onPressed: () => _deleteSubject(subject),
                            ),
                          ],
                        )
                      : null,
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildMarksTab() {
    _ensureGrid();
    final subjects = _subjectsForSelectedClass();
    final subject = _selectedSubject;
    final roster = _rosterForSelectedClass();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _classPicker(),
          const SizedBox(height: 12),
          if (subjects.isEmpty)
            const Text(
              'Add subjects for this class first (Subjects tab).\n'
              'پہلے اس کلاس کے مضامین شامل کریں۔',
            )
          else ...[
            DropdownButtonFormField<String>(
              value: _selectedSubjectId,
              decoration: const InputDecoration(
                labelText: 'Subject / مضمون',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final s in subjects)
                  DropdownMenuItem(
                    value: s.id,
                    child: Text(
                        '${s.subjectName} (Total ${examNumText(s.totalMarks)})'),
                  ),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedSubjectId = value;
                  _gridSignature = null;
                });
              },
            ),
            const SizedBox(height: 16),
            if (roster.isEmpty)
              const Text(
                'No students in this class.\nاس کلاس میں کوئی طالب علم نہیں۔',
              )
            else ...[
              for (final student in roster) _buildMarksRow(student, subject!),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveMarks,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_rounded),
                  label: const Text('Save All Marks / تمام نمبر محفوظ کریں'),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildMarksRow(ExamRosterStudent student, ExamSubject subject) {
    final key = examRollKey(student.rollNumber);
    final absent = _absentRolls.contains(key);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(student.name,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    'Roll ${student.rollNumber}'
                    '${student.sectionName != null ? ' • Section ${student.sectionName}' : ''}',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 110,
              child: TextField(
                controller: _markControllers[key],
                enabled: !absent,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Marks / ${examNumText(subject.totalMarks)}',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                Checkbox(
                  value: absent,
                  onChanged: (value) {
                    setState(() {
                      if (value ?? false) {
                        _absentRolls.add(key);
                      } else {
                        _absentRolls.remove(key);
                      }
                    });
                  },
                ),
                const Text('Absent', style: TextStyle(fontSize: 10)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsTab() {
    final subjects = _subjectsForSelectedClass();
    final roster = _rosterForSelectedClass();
    final rows = buildResultSheet(
      subjects: subjects,
      marks: _marks,
      roster: roster,
      scale: _scale,
    );
    final hasSections = rows.any((r) => r.sectionPosition != null);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _classPicker(),
          const SizedBox(height: 8),
          Text(
            widget.exam.isPublished
                ? 'Published — visible to parents/students / شائع شدہ'
                : 'Not published — staff only / غیر شائع (صرف عملہ)',
            style: TextStyle(
              color: widget.exam.isPublished ? Colors.green : Colors.orange,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          if (subjects.isEmpty)
            const Text('No subjects for this class yet.')
          else if (rows.isEmpty)
            const Text('No students/marks for this class yet.')
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  const DataColumn(label: Text('Pos')),
                  if (hasSections) const DataColumn(label: Text('Sec Pos')),
                  const DataColumn(label: Text('Roll')),
                  const DataColumn(label: Text('Student')),
                  for (final s in subjects)
                    DataColumn(
                        label: Text(
                            '${s.subjectName}\n/${examNumText(s.totalMarks)}'),
                        numeric: true),
                  const DataColumn(label: Text('Total'), numeric: true),
                  const DataColumn(label: Text('%'), numeric: true),
                  const DataColumn(label: Text('Grade')),
                  const DataColumn(label: Text('Result')),
                  const DataColumn(label: Text('Card')),
                ],
                rows: [
                  for (final row in rows)
                    DataRow(cells: [
                      DataCell(Text(row.position?.toString() ?? '—')),
                      if (hasSections)
                        DataCell(Text(row.sectionPosition?.toString() ?? '—')),
                      DataCell(Text(row.student.rollNumber)),
                      DataCell(Text(row.student.name)),
                      for (final s in subjects)
                        DataCell(Text(
                          row.marksBySubjectId[s.id]?.isAbsent ?? false
                              ? 'Abs'
                              : row.marksBySubjectId[s.id] == null
                                  ? '—'
                                  : examNumText(
                                      row.marksBySubjectId[s.id]!.countedMarks),
                        )),
                      DataCell(Text(
                          '${examNumText(row.obtainedMarks)}/${examNumText(row.totalMarks)}')),
                      DataCell(Text('${row.percentage.toStringAsFixed(1)}%')),
                      DataCell(Text(row.grade)),
                      DataCell(Text(
                        row.hasMissingMarks
                            ? 'Incomplete'
                            : row.isPass
                                ? 'Pass'
                                : 'Fail',
                        style: TextStyle(
                          color: row.isPass && !row.hasMissingMarks
                              ? Colors.green
                              : Colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      )),
                      DataCell(Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.print_rounded, size: 20),
                            tooltip: 'Print report card',
                            onPressed: () =>
                                _printReportCard(row, subjects, share: false),
                          ),
                          IconButton(
                            icon: const Icon(Icons.share_rounded, size: 20),
                            tooltip: 'Share report card',
                            onPressed: () =>
                                _printReportCard(row, subjects, share: true),
                          ),
                        ],
                      )),
                    ]),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Add/edit exam subject: class picker (structure/grade text, free
/// text allowed), subject picker from structure subjects or free
/// text, total/pass marks.
class _ExamSubjectFormDialog extends StatefulWidget {
  final String examId;
  final ExamSubject? existing;
  final List<_ClassChoice> classChoices;
  final List<Subject> structureSubjects;
  final String? initialClassKey;

  const _ExamSubjectFormDialog({
    required this.examId,
    this.existing,
    required this.classChoices,
    required this.structureSubjects,
    this.initialClassKey,
  });

  @override
  State<_ExamSubjectFormDialog> createState() => _ExamSubjectFormDialogState();
}

class _ExamSubjectFormDialogState extends State<_ExamSubjectFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _className;
  late final TextEditingController _subjectName;
  late final TextEditingController _totalMarks;
  late final TextEditingController _passMarks;
  String? _classId;
  String? _subjectId;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    var initialClass = e?.className ?? '';
    _classId = e?.classId;
    if (initialClass.isEmpty && widget.initialClassKey != null) {
      for (final choice in widget.classChoices) {
        if (choice.key == widget.initialClassKey) {
          initialClass = choice.name;
          _classId = choice.classId;
        }
      }
    }
    _className = TextEditingController(text: initialClass);
    _subjectName = TextEditingController(text: e?.subjectName ?? '');
    _subjectId = e?.subjectId;
    _totalMarks =
        TextEditingController(text: examNumText(e?.totalMarks ?? 100));
    _passMarks = TextEditingController(text: examNumText(e?.passMarks ?? 33));
  }

  @override
  void dispose() {
    _className.dispose();
    _subjectName.dispose();
    _totalMarks.dispose();
    _passMarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit Subject / ترمیم' : 'Add Subject / مضمون'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.classChoices.isNotEmpty)
                DropdownButtonFormField<String>(
                  value:
                      widget.classChoices.any((c) => c.name == _className.text)
                          ? _className.text
                          : null,
                  decoration: const InputDecoration(
                      labelText: 'Class / کلاس (pick or type below)'),
                  items: [
                    for (final choice in widget.classChoices)
                      DropdownMenuItem(
                          value: choice.name, child: Text(choice.name)),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _className.text = value;
                      _classId = widget.classChoices
                          .firstWhere((c) => c.name == value)
                          .classId;
                    });
                  },
                ),
              TextFormField(
                controller: _className,
                decoration: const InputDecoration(
                    labelText: 'Class Name / کلاس کا نام *'),
                onChanged: (_) => _classId = null,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Class name is required'
                    : null,
              ),
              if (widget.structureSubjects.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: widget.structureSubjects
                          .any((s) => s.name == _subjectName.text)
                      ? _subjectName.text
                      : null,
                  decoration: const InputDecoration(
                      labelText: 'Subject / مضمون (pick or type below)'),
                  items: [
                    for (final subject in widget.structureSubjects)
                      DropdownMenuItem(
                          value: subject.name, child: Text(subject.name)),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _subjectName.text = value;
                      _subjectId = widget.structureSubjects
                          .firstWhere((s) => s.name == value)
                          .id;
                    });
                  },
                ),
              TextFormField(
                controller: _subjectName,
                decoration: const InputDecoration(
                    labelText: 'Subject Name / مضمون کا نام *'),
                onChanged: (_) => _subjectId = null,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Subject name is required'
                    : null,
              ),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _totalMarks,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Total Marks / کل نمبر'),
                      validator: (v) {
                        final value = double.tryParse(v?.trim() ?? '');
                        return (value == null || value <= 0)
                            ? 'Enter total > 0'
                            : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _passMarks,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Pass Marks / پاس نمبر'),
                      validator: (v) {
                        final value = double.tryParse(v?.trim() ?? '');
                        final total =
                            double.tryParse(_totalMarks.text.trim()) ?? 0;
                        if (value == null || value < 0) {
                          return 'Enter pass marks';
                        }
                        return value > total
                            ? 'Pass cannot exceed total'
                            : null;
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            Navigator.of(context).pop(ExamSubject(
              id: widget.existing?.id ?? '',
              examId: widget.examId,
              classId: _classId,
              className: _className.text.trim(),
              subjectId: _subjectId,
              subjectName: _subjectName.text.trim(),
              totalMarks: double.parse(_totalMarks.text.trim()),
              passMarks: double.parse(_passMarks.text.trim()),
            ));
          },
          child: const Text('Save / محفوظ کریں'),
        ),
      ],
    );
  }
}
