import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/confirm_delete_dialog.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/structure_management/data/datasources/structure_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/structure_management/domain/entities/structure.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';

/// Phase 6a: Classes & structure management — classes, sections
/// (class teacher + capacity), subjects, subject assignments,
/// academic years, and bulk promotion.
///
/// Admin/principal manage; teacher/accountant read only (the database
/// RLS enforces the same). Before supabase/phase6a_structure.sql runs
/// the page shows the Urdu setup message instead of crashing.
class StructureManagementPage extends StatefulWidget {
  /// Injectable for tests; default to the real datasources.
  final StructureRemoteDataSource? dataSource;
  final TeacherRemoteDataSource? teacherDataSource;

  const StructureManagementPage({
    super.key,
    this.dataSource,
    this.teacherDataSource,
  });

  @override
  State<StructureManagementPage> createState() =>
      _StructureManagementPageState();
}

class _StructureManagementPageState extends State<StructureManagementPage> {
  late final StructureRemoteDataSource _dataSource =
      widget.dataSource ?? StructureRemoteDataSourceImpl();
  late final TeacherRemoteDataSource _teacherDataSource =
      widget.teacherDataSource ?? TeacherRemoteDataSourceImpl();

  bool _loading = true;
  bool _busy = false;
  bool _setupMissing = false;
  String? _errorMessage;
  StructureSnapshot _snapshot = const StructureSnapshot();
  List<Teacher> _teachers = const [];

  bool get _canManage {
    try {
      final authState = context.read<AuthBloc>().state;
      return authState is AuthenticatedState &&
          (authState.user.role == UserRole.admin ||
              authState.user.role == UserRole.principal);
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
      _setupMissing = false;
    });
    try {
      final snapshot = await _dataSource.loadStructure();
      // Teachers feed the class-teacher / assignment pickers; a
      // failure there must not hide the structure itself.
      var teachers = _teachers;
      try {
        teachers = await _teacherDataSource.getTeachers();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _teachers = teachers;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _setupMissing = e is Phase6SetupException;
        _errorMessage = friendlyErrorMessage(e, action: 'load class structure');
      });
    }
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(success), backgroundColor: Colors.green),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e)),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _teacherName(String? teacherId) {
    if (teacherId == null) return '';
    for (final t in _teachers) {
      if (t.id == teacherId) return t.name;
    }
    return '';
  }

  String _yearName(String? yearId) {
    if (yearId == null) return '';
    for (final y in _snapshot.academicYears) {
      if (y.id == yearId) return y.name;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final canManage = _canManage;
    return DefaultTabController(
      length: canManage ? 4 : 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Classes & Subjects / کلاسز و مضامین'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh / تروتازہ کریں',
              onPressed: _loading || _busy ? null : _load,
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              const Tab(text: 'Classes / کلاسز'),
              const Tab(text: 'Subjects / مضامین'),
              const Tab(text: 'Academic Years / تعلیمی سال'),
              if (canManage) const Tab(text: 'Promotion / ترقی'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _setupMissing
                ? _buildSetupState()
                : _errorMessage != null
                    ? AppErrorWidget(message: _errorMessage!, onRetry: _load)
                    : TabBarView(
                        children: [
                          _buildClassesTab(canManage),
                          _buildSubjectsTab(canManage),
                          _buildYearsTab(canManage),
                          if (canManage) _buildPromotionTab(),
                        ],
                      ),
      ),
    );
  }

  Widget _buildSetupState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.construction_rounded,
                size: 56, color: Colors.orange),
            const SizedBox(height: 16),
            const Text(
              phase6aSetupUrdu,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 10),
            const Text(
              phase6aSetupEnglish,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            AppButton(
              text: 'Retry / دوبارہ کوشش کریں',
              icon: Icons.refresh_rounded,
              onPressed: _load,
            ),
          ],
        ),
      ),
    );
  }

  // -- Classes tab ----------------------------------------------------------

  Widget _buildClassesTab(bool canManage) {
    return Column(
      children: [
        Expanded(
          child: _snapshot.classes.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No classes yet. / ابھی کوئی کلاس موجود نہیں۔\n'
                      'Add the first class with the button below.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _snapshot.classes.length,
                  itemBuilder: (context, index) {
                    final schoolClass = _snapshot.classes[index];
                    final sections = _snapshot.sectionsForClass(schoolClass.id);
                    final yearName = _yearName(schoolClass.academicYearId);
                    return Card(
                      child: ExpansionTile(
                        leading: const Icon(Icons.school_rounded),
                        title: Text(
                          schoolClass.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text([
                          if (yearName.isNotEmpty) yearName,
                          '${sections.length} section(s)',
                        ].join(' • ')),
                        trailing: canManage
                            ? PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    _showClassDialog(existing: schoolClass);
                                  } else if (value == 'section') {
                                    _showSectionDialog(
                                        schoolClass: schoolClass);
                                  } else if (value == 'delete') {
                                    _deleteClass(schoolClass);
                                  }
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Edit Class / ترمیم')),
                                  PopupMenuItem(
                                      value: 'section',
                                      child: Text(
                                          'Add Section / سیکشن شامل کریں')),
                                  PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete / حذف کریں')),
                                ],
                              )
                            : null,
                        children: [
                          if (sections.isEmpty)
                            const ListTile(
                              title: Text('No sections / کوئی سیکشن نہیں'),
                            ),
                          ...sections.map((section) {
                            final teacherName =
                                _teacherName(section.classTeacherId);
                            return ListTile(
                              leading: const Icon(Icons.groups_rounded),
                              title: Text('Section ${section.name}'),
                              subtitle: Text([
                                if (teacherName.isNotEmpty)
                                  'Class teacher: $teacherName',
                                if (section.capacity != null)
                                  'Capacity: ${section.capacity}',
                              ].join(' • ')),
                              trailing: canManage
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.edit_rounded),
                                          tooltip: 'Edit section',
                                          onPressed: _busy
                                              ? null
                                              : () => _showSectionDialog(
                                                    schoolClass: schoolClass,
                                                    existing: section,
                                                  ),
                                        ),
                                        IconButton(
                                          icon:
                                              const Icon(Icons.delete_rounded),
                                          tooltip: 'Delete section',
                                          onPressed: _busy
                                              ? null
                                              : () => _deleteSection(section),
                                        ),
                                      ],
                                    )
                                  : null,
                            );
                          }),
                        ],
                      ),
                    );
                  },
                ),
        ),
        if (canManage)
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: AppButton(
                text: 'Add Class / کلاس شامل کریں',
                icon: Icons.add_rounded,
                isLoading: _busy,
                onPressed: _busy ? null : () => _showClassDialog(),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _deleteClass(SchoolClass schoolClass) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete Class / کلاس حذف کریں',
      message: 'Delete "${schoolClass.name}"? Its sections and subject '
          'assignments are removed too. Students keep their records; '
          'only the class link is cleared.\n'
          'طلباء کا ریکارڈ محفوظ رہے گا، صرف کلاس کا تعلق ختم ہوگا۔',
    );
    if (!confirmed) return;
    await _run(
      () => _dataSource.deleteClass(schoolClass.id),
      'Class deleted / کلاس حذف ہو گئی',
    );
  }

  Future<void> _deleteSection(ClassSection section) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete Section / سیکشن حذف کریں',
      message: 'Delete section "${section.name}"? Students keep their '
          'records; only the section link is cleared.',
    );
    if (!confirmed) return;
    await _run(
      () => _dataSource.deleteSection(section.id),
      'Section deleted / سیکشن حذف ہو گیا',
    );
  }

  // -- Subjects tab -----------------------------------------------------------

  Widget _buildSubjectsTab(bool canManage) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Subjects / مضامین',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              if (canManage)
                TextButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Subject'),
                  onPressed: _busy ? null : () => _showSubjectDialog(),
                ),
            ],
          ),
          if (_snapshot.subjects.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No subjects yet. / ابھی کوئی مضمون موجود نہیں۔'),
            ),
          ..._snapshot.subjects.map((subject) => Card(
                child: ListTile(
                  leading: const Icon(Icons.menu_book_rounded),
                  title: Text(subject.name),
                  subtitle: (subject.code?.isNotEmpty ?? false)
                      ? Text('Code: ${subject.code}')
                      : null,
                  trailing: canManage
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_rounded),
                              tooltip: 'Edit subject',
                              onPressed: _busy
                                  ? null
                                  : () => _showSubjectDialog(existing: subject),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_rounded),
                              tooltip: 'Delete subject',
                              onPressed:
                                  _busy ? null : () => _deleteSubject(subject),
                            ),
                          ],
                        )
                      : null,
                ),
              )),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Subject Assignments / مضمون کی تفویض',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              if (canManage)
                TextButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Assign'),
                  onPressed: _busy ? null : _showAssignmentDialog,
                ),
            ],
          ),
          const Text(
            'Which teacher teaches which subject to which class/section.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          if (_snapshot.assignments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No assignments yet. / ابھی کوئی تفویض موجود نہیں۔'),
            ),
          ..._snapshot.assignments.map((assignment) {
            final className =
                _snapshot.classById(assignment.classId)?.name ?? '';
            final sectionName =
                _snapshot.sectionById(assignment.sectionId)?.name;
            final subjectName = _snapshot.subjects
                .where((s) => s.id == assignment.subjectId)
                .map((s) => s.name)
                .firstOrNull;
            final teacherName = _teacherName(assignment.teacherId);
            return Card(
              child: ListTile(
                leading: const Icon(Icons.assignment_ind_rounded),
                title: Text(subjectName ?? 'Subject'),
                subtitle: Text([
                  className,
                  if (sectionName != null) 'Section $sectionName',
                  if (teacherName.isNotEmpty) teacherName,
                ].where((part) => part.isNotEmpty).join(' • ')),
                trailing: canManage
                    ? IconButton(
                        icon: const Icon(Icons.delete_rounded),
                        tooltip: 'Remove assignment',
                        onPressed: _busy
                            ? null
                            : () => _run(
                                  () => _dataSource
                                      .deleteAssignment(assignment.id),
                                  'Assignment removed / تفویض ختم ہو گئی',
                                ),
                      )
                    : null,
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _deleteSubject(Subject subject) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete Subject / مضمون حذف کریں',
      message: 'Delete "${subject.name}"? Its subject assignments are '
          'removed too.',
    );
    if (!confirmed) return;
    await _run(
      () => _dataSource.deleteSubject(subject.id),
      'Subject deleted / مضمون حذف ہو گیا',
    );
  }

  // -- Academic years tab -----------------------------------------------------

  Widget _buildYearsTab(bool canManage) {
    return Column(
      children: [
        Expanded(
          child: _snapshot.academicYears.isEmpty
              ? const Center(
                  child: Text(
                      'No academic years yet. / ابھی کوئی تعلیمی سال نہیں۔'),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _snapshot.academicYears.length,
                  itemBuilder: (context, index) {
                    final year = _snapshot.academicYears[index];
                    final range = [
                      if (year.startDate != null)
                        '${year.startDate!.day}/${year.startDate!.month}/${year.startDate!.year}',
                      if (year.endDate != null)
                        '${year.endDate!.day}/${year.endDate!.month}/${year.endDate!.year}',
                    ].join(' – ');
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          year.isCurrent
                              ? Icons.star_rounded
                              : Icons.calendar_month_rounded,
                          color: year.isCurrent ? Colors.amber : null,
                        ),
                        title: Text(year.name),
                        subtitle: Text([
                          if (year.isCurrent) 'Current year / موجودہ سال',
                          if (range.isNotEmpty) range,
                        ].join(' • ')),
                        trailing: canManage
                            ? PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'current') {
                                    _run(
                                      () => _dataSource
                                          .setCurrentAcademicYear(year.id),
                                      'Current year set / موجودہ سال مقرر ہو گیا',
                                    );
                                  } else if (value == 'edit') {
                                    _showYearDialog(existing: year);
                                  } else if (value == 'delete') {
                                    _deleteYear(year);
                                  }
                                },
                                itemBuilder: (context) => [
                                  if (!year.isCurrent)
                                    const PopupMenuItem(
                                      value: 'current',
                                      child: Text(
                                          'Set as Current / موجودہ سال بنائیں'),
                                    ),
                                  const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Edit / ترمیم')),
                                  const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete / حذف کریں')),
                                ],
                              )
                            : null,
                      ),
                    );
                  },
                ),
        ),
        if (canManage)
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: AppButton(
                text: 'Add Academic Year / تعلیمی سال شامل کریں',
                icon: Icons.add_rounded,
                isLoading: _busy,
                onPressed: _busy ? null : () => _showYearDialog(),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _deleteYear(AcademicYear year) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete Academic Year / تعلیمی سال حذف کریں',
      message: 'Delete "${year.name}"? Classes linked to it keep existing; '
          'only the year link is cleared.',
    );
    if (!confirmed) return;
    await _run(
      () => _dataSource.deleteAcademicYear(year.id),
      'Academic year deleted / تعلیمی سال حذف ہو گیا',
    );
  }

  // -- Promotion tab ----------------------------------------------------------

  String? _promoSourceClassId;
  String? _promoSourceSectionId;
  String? _promoTargetYearId;
  String? _promoTargetClassId;
  String? _promoTargetSectionId;
  List<PromotionCandidate> _promoCandidates = const [];
  Set<String> _promoSelectedIds = {};
  bool _promoLoading = false;

  List<SchoolClass> get _promoTargetClasses {
    if (_promoTargetYearId == null) return _snapshot.classes;
    // Classes of the chosen year, plus unassigned classes (they can
    // be promoted into before being attached to a year).
    return _snapshot.classes
        .where((c) =>
            c.academicYearId == null || c.academicYearId == _promoTargetYearId)
        .toList();
  }

  Future<void> _loadPromoCandidates() async {
    final classId = _promoSourceClassId;
    if (classId == null) {
      setState(() {
        _promoCandidates = const [];
        _promoSelectedIds = {};
      });
      return;
    }
    setState(() => _promoLoading = true);
    try {
      final candidates = await _dataSource.getPromotionCandidates(
        classId: classId,
        sectionId: _promoSourceSectionId,
      );
      if (!mounted) return;
      setState(() {
        _promoCandidates = candidates;
        _promoSelectedIds = candidates.map((c) => c.studentId).toSet();
        _promoLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _promoLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(friendlyErrorMessage(e, action: 'load students to promote')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _confirmPromotion() async {
    final sourceClass = _snapshot.classById(_promoSourceClassId);
    final targetClass = _snapshot.classById(_promoTargetClassId);
    final selected = _promoCandidates
        .where((c) => _promoSelectedIds.contains(c.studentId))
        .toList();
    if (sourceClass == null || targetClass == null || selected.isEmpty) {
      return;
    }
    if (sourceClass.id == targetClass.id &&
        _promoSourceSectionId == _promoTargetSectionId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Source and target are the same class/section. / '
            'ماخذ اور منزل ایک ہی کلاس/سیکشن ہے۔',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    final sourceSection = _snapshot.sectionById(_promoSourceSectionId)?.name;
    final targetSection = _snapshot.sectionById(_promoTargetSectionId)?.name;
    final targetYear = _yearName(_promoTargetYearId);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Promote Students / طلباء کی ترقی'),
        content: Text(
          'Move ${selected.length} student(s) from '
          '${sourceClass.name}${sourceSection == null ? '' : ' (Section $sourceSection)'} '
          'to ${targetClass.name}'
          '${targetSection == null ? '' : ' (Section $targetSection)'}'
          '${targetYear.isEmpty ? '' : ' — $targetYear'}?\n\n'
          'Roll numbers are kept where free in the target class; '
          'otherwise the next free roll is assigned.\n'
          'رول نمبر برقرار رہے گا جہاں ممکن ہو، ورنہ اگلا خالی رول نمبر دیا جائے گا۔',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Promote / ترقی دیں'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final result = await _dataSource.promoteStudents(
        candidates: selected,
        targetClass: targetClass,
        targetSectionId: _promoTargetSectionId,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Promotion Done / ترقی مکمل'),
          content: Text(
            'Moved: ${result.movedCount} student(s)\n'
            'Roll numbers kept: ${result.rollsKeptCount}\n'
            'New roll numbers assigned: ${result.rollsReassignedCount}'
            '${result.failedStudentNames.isEmpty ? '' : '\nCould not move: ${result.failedStudentNames.join(', ')}'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      await _load();
      await _loadPromoCandidates();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'promote students')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _promoDropdown({
    required String label,
    required String? value,
    required List<DropdownMenuItem<String?>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String?>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: items,
      onChanged: _busy ? null : onChanged,
    );
  }

  List<DropdownMenuItem<String?>> _classItems(
    List<SchoolClass> classes, {
    required String noneLabel,
  }) {
    return [
      DropdownMenuItem<String?>(value: null, child: Text(noneLabel)),
      ...classes.map((c) => DropdownMenuItem<String?>(
            value: c.id,
            child: Text(c.name, overflow: TextOverflow.ellipsis),
          )),
    ];
  }

  List<DropdownMenuItem<String?>> _sectionItems(
    String? classId, {
    required String noneLabel,
  }) {
    return [
      DropdownMenuItem<String?>(value: null, child: Text(noneLabel)),
      ..._snapshot.sectionsForClass(classId).map(
            (s) => DropdownMenuItem<String?>(
              value: s.id,
              child: Text('Section ${s.name}', overflow: TextOverflow.ellipsis),
            ),
          ),
    ];
  }

  Widget _buildPromotionTab() {
    final selectedCount = _promoSelectedIds.length;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'From (current class) / موجودہ کلاس سے',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _promoDropdown(
            label: 'Source Class / ماخذ کلاس',
            value: _promoSourceClassId,
            items: _classItems(_snapshot.classes,
                noneLabel: 'Select class / کلاس منتخب کریں'),
            onChanged: (value) {
              setState(() {
                _promoSourceClassId = value;
                _promoSourceSectionId = null;
              });
              _loadPromoCandidates();
            },
          ),
          const SizedBox(height: 12),
          _promoDropdown(
            label: 'Source Section / ماخذ سیکشن',
            value: _promoSourceSectionId,
            items: _sectionItems(_promoSourceClassId,
                noneLabel: 'All Sections / تمام سیکشن'),
            onChanged: (value) {
              setState(() => _promoSourceSectionId = value);
              _loadPromoCandidates();
            },
          ),
          const SizedBox(height: 20),
          const Text(
            'To (new class) / نئی کلاس میں',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _promoDropdown(
            label: 'Academic Year / تعلیمی سال',
            value: _promoTargetYearId,
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Any Year / کوئی بھی سال'),
              ),
              ..._snapshot.academicYears.map(
                (y) => DropdownMenuItem<String?>(
                  value: y.id,
                  child: Text(
                    y.isCurrent ? '${y.name} (current)' : y.name,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            onChanged: (value) {
              setState(() {
                _promoTargetYearId = value;
                if (!_promoTargetClasses
                    .any((c) => c.id == _promoTargetClassId)) {
                  _promoTargetClassId = null;
                  _promoTargetSectionId = null;
                }
              });
            },
          ),
          const SizedBox(height: 12),
          _promoDropdown(
            label: 'Target Class / منزل کلاس',
            value: _promoTargetClassId,
            items: _classItems(_promoTargetClasses,
                noneLabel: 'Select class / کلاس منتخب کریں'),
            onChanged: (value) {
              setState(() {
                _promoTargetClassId = value;
                _promoTargetSectionId = null;
              });
            },
          ),
          const SizedBox(height: 12),
          _promoDropdown(
            label: 'Target Section / منزل سیکشن',
            value: _promoTargetSectionId,
            items: _sectionItems(_promoTargetClassId,
                noneLabel: 'No Section / سیکشن نہیں'),
            onChanged: (value) => setState(() => _promoTargetSectionId = value),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Students / طلباء ($selectedCount selected)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              if (_promoCandidates.isNotEmpty)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            if (selectedCount == _promoCandidates.length) {
                              _promoSelectedIds = {};
                            } else {
                              _promoSelectedIds = _promoCandidates
                                  .map((c) => c.studentId)
                                  .toSet();
                            }
                          }),
                  child: Text(selectedCount == _promoCandidates.length
                      ? 'Select None'
                      : 'Select All'),
                ),
            ],
          ),
          if (_promoLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_promoSourceClassId == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Select a source class to see its students.'),
            )
          else if (_promoCandidates.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                  'No students in this class/section. / اس کلاس میں کوئی طالب علم نہیں۔'),
            )
          else
            ..._promoCandidates.map((candidate) => CheckboxListTile(
                  dense: true,
                  value: _promoSelectedIds.contains(candidate.studentId),
                  title: Text(candidate.studentName),
                  subtitle: Text('Roll: ${candidate.currentRollNumber}'),
                  onChanged: _busy
                      ? null
                      : (checked) => setState(() {
                            if (checked ?? false) {
                              _promoSelectedIds.add(candidate.studentId);
                            } else {
                              _promoSelectedIds.remove(candidate.studentId);
                            }
                          }),
                )),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              text: 'Promote Selected / منتخب طلباء کی ترقی',
              icon: Icons.trending_up_rounded,
              isLoading: _busy,
              onPressed: (_busy ||
                      _promoSourceClassId == null ||
                      _promoTargetClassId == null ||
                      selectedCount == 0)
                  ? null
                  : _confirmPromotion,
            ),
          ),
        ],
      ),
    );
  }

  // -- Add/edit dialogs ---------------------------------------------------------

  Future<void> _showClassDialog({SchoolClass? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: existing?.name ?? '');
    final orderController = TextEditingController(
      text: existing == null
          ? '${_snapshot.classes.length + 1}'
          : '${existing.levelOrder}',
    );
    var yearId = existing?.academicYearId ?? _snapshot.currentYear?.id;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(existing == null
              ? 'Add Class / کلاس شامل کریں'
              : 'Edit Class / کلاس میں ترمیم'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Class Name / کلاس کا نام',
                      hintText: 'e.g. Hifz, Nazra, Class 5',
                    ),
                    validator: (v) =>
                        requiredFieldValidator(v, label: 'Class name'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: orderController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Level / Order (ترتیب)',
                      hintText: 'Lower numbers list first',
                    ),
                    validator: (v) {
                      final text = v?.trim() ?? '';
                      if (text.isEmpty) return null;
                      return int.tryParse(text) == null
                          ? 'Enter a whole number / عدد درج کریں'
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    value: yearId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Academic Year / تعلیمی سال',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('No Year / سال نہیں'),
                      ),
                      ..._snapshot.academicYears.map(
                        (y) => DropdownMenuItem<String?>(
                          value: y.id,
                          child: Text(y.name, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (value) => setDialogState(() => yearId = value),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(true);
                }
              },
              child: const Text('Save / محفوظ کریں'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final name = nameController.text.trim();
    final order = int.tryParse(orderController.text.trim()) ?? 0;
    if (existing == null) {
      await _run(
        () => _dataSource.addClass(
          name: name,
          levelOrder: order,
          academicYearId: yearId,
        ),
        'Class added / کلاس شامل ہو گئی',
      );
    } else {
      await _run(
        () => _dataSource.updateClass(SchoolClass(
          id: existing.id,
          name: name,
          levelOrder: order,
          academicYearId: yearId,
        )),
        'Class updated / کلاس اپ ڈیٹ ہو گئی',
      );
    }
  }

  Future<void> _showSectionDialog({
    required SchoolClass schoolClass,
    ClassSection? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: existing?.name ?? '');
    final capacityController = TextEditingController(
      text: existing?.capacity?.toString() ?? '',
    );
    var classTeacherId = existing?.classTeacherId;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(existing == null
              ? 'Add Section — ${schoolClass.name}'
              : 'Edit Section — ${schoolClass.name}'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Section Name / سیکشن کا نام',
                      hintText: 'e.g. A, B, Morning',
                    ),
                    validator: (v) =>
                        requiredFieldValidator(v, label: 'Section name'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    value: classTeacherId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Class Teacher / نگران استاد',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('No Class Teacher / نگران نہیں'),
                      ),
                      ..._teachers.map(
                        (t) => DropdownMenuItem<String?>(
                          value: t.id,
                          child: Text(t.name, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => classTeacherId = value),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: capacityController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Capacity / گنجائش (optional)',
                    ),
                    validator: (v) {
                      final text = v?.trim() ?? '';
                      if (text.isEmpty) return null;
                      final value = int.tryParse(text);
                      return (value == null || value <= 0)
                          ? 'Enter a positive whole number'
                          : null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(true);
                }
              },
              child: const Text('Save / محفوظ کریں'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final name = nameController.text.trim();
    final capacity = int.tryParse(capacityController.text.trim());
    if (existing == null) {
      await _run(
        () => _dataSource.addSection(
          classId: schoolClass.id,
          name: name,
          classTeacherId: classTeacherId,
          capacity: capacity,
        ),
        'Section added / سیکشن شامل ہو گیا',
      );
    } else {
      await _run(
        () => _dataSource.updateSection(ClassSection(
          id: existing.id,
          classId: schoolClass.id,
          name: name,
          classTeacherId: classTeacherId,
          capacity: capacity,
        )),
        'Section updated / سیکشن اپ ڈیٹ ہو گیا',
      );
    }
  }

  Future<void> _showSubjectDialog({Subject? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: existing?.name ?? '');
    final codeController = TextEditingController(text: existing?.code ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(existing == null
            ? 'Add Subject / مضمون شامل کریں'
            : 'Edit Subject / مضمون میں ترمیم'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Subject Name / مضمون کا نام',
                    hintText: 'e.g. Quran, Urdu, Mathematics',
                  ),
                  validator: (v) =>
                      requiredFieldValidator(v, label: 'Subject name'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: codeController,
                  decoration: const InputDecoration(
                    labelText: 'Code / کوڈ (optional)',
                    hintText: 'e.g. QUR-101',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Save / محفوظ کریں'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final name = nameController.text.trim();
    final code = codeController.text.trim();
    if (existing == null) {
      await _run(
        () => _dataSource.addSubject(name: name, code: code),
        'Subject added / مضمون شامل ہو گیا',
      );
    } else {
      await _run(
        () => _dataSource
            .updateSubject(Subject(id: existing.id, name: name, code: code)),
        'Subject updated / مضمون اپ ڈیٹ ہو گیا',
      );
    }
  }

  Future<void> _showAssignmentDialog() async {
    if (_snapshot.classes.isEmpty ||
        _snapshot.subjects.isEmpty ||
        _teachers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add at least one class, one subject and one teacher '
            'first. / پہلے کلاس، مضمون اور استاد شامل کریں۔',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    final formKey = GlobalKey<FormState>();
    String? classId;
    String? sectionId;
    String? subjectId;
    String? teacherId;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Assign Subject / مضمون تفویض کریں'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: classId,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Class / کلاس'),
                    items: _snapshot.classes
                        .map((c) => DropdownMenuItem<String>(
                              value: c.id,
                              child:
                                  Text(c.name, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    validator: (v) =>
                        v == null ? 'Select a class / کلاس منتخب کریں' : null,
                    onChanged: (value) => setDialogState(() {
                      classId = value;
                      sectionId = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    value: sectionId,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Section / سیکشن'),
                    items: _sectionItems(classId,
                        noneLabel: 'Whole Class / پوری کلاس'),
                    onChanged: (value) =>
                        setDialogState(() => sectionId = value),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: subjectId,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Subject / مضمون'),
                    items: _snapshot.subjects
                        .map((s) => DropdownMenuItem<String>(
                              value: s.id,
                              child:
                                  Text(s.name, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    validator: (v) => v == null
                        ? 'Select a subject / مضمون منتخب کریں'
                        : null,
                    onChanged: (value) =>
                        setDialogState(() => subjectId = value),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: teacherId,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Teacher / استاد'),
                    items: _teachers
                        .map((t) => DropdownMenuItem<String>(
                              value: t.id,
                              child:
                                  Text(t.name, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    validator: (v) => v == null
                        ? 'Select a teacher / استاد منتخب کریں'
                        : null,
                    onChanged: (value) =>
                        setDialogState(() => teacherId = value),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(true);
                }
              },
              child: const Text('Save / محفوظ کریں'),
            ),
          ],
        ),
      ),
    );
    if (saved != true ||
        classId == null ||
        subjectId == null ||
        teacherId == null) {
      return;
    }
    await _run(
      () => _dataSource.addAssignment(
        classId: classId!,
        sectionId: sectionId,
        subjectId: subjectId!,
        teacherId: teacherId!,
      ),
      'Subject assigned / مضمون تفویض ہو گیا',
    );
  }

  Future<void> _showYearDialog({AcademicYear? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: existing?.name ?? '');
    var startDate = existing?.startDate;
    var endDate = existing?.endDate;

    String formatDate(DateTime? date) => date == null
        ? 'Not set / مقرر نہیں'
        : '${date.day}/${date.month}/${date.year}';

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(existing == null
              ? 'Add Academic Year / تعلیمی سال شامل کریں'
              : 'Edit Academic Year / تعلیمی سال میں ترمیم'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Year Name / سال کا نام',
                      hintText: 'e.g. 1447-1448 AH or 2026-27',
                    ),
                    validator: (v) =>
                        requiredFieldValidator(v, label: 'Year name'),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today_rounded),
                    title: const Text('Start Date / آغاز'),
                    subtitle: Text(formatDate(startDate)),
                    trailing: const Icon(Icons.edit_calendar_rounded),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: dialogContext,
                        initialDate: startDate ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setDialogState(() => startDate = picked);
                      }
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_rounded),
                    title: const Text('End Date / اختتام'),
                    subtitle: Text(formatDate(endDate)),
                    trailing: const Icon(Icons.edit_calendar_rounded),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: dialogContext,
                        initialDate: endDate ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setDialogState(() => endDate = picked);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(true);
                }
              },
              child: const Text('Save / محفوظ کریں'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final name = nameController.text.trim();
    if (existing == null) {
      await _run(
        () => _dataSource.addAcademicYear(
          name: name,
          startDate: startDate,
          endDate: endDate,
        ),
        'Academic year added / تعلیمی سال شامل ہو گیا',
      );
    } else {
      await _run(
        () => _dataSource.updateAcademicYear(AcademicYear(
          id: existing.id,
          name: name,
          startDate: startDate,
          endDate: endDate,
          isCurrent: existing.isCurrent,
        )),
        'Academic year updated / تعلیمی سال اپ ڈیٹ ہو گیا',
      );
    }
  }
}
