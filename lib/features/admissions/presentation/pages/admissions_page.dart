import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/admissions/data/admissions_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/admissions/domain/admission_logic.dart';
import 'package:faiz_ul_kitab/features/admissions/presentation/admission_form_pdf.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

/// Phase 8C admissions pipeline (route /admissions, admin/principal
/// only — enforced in AppRouter, re-checked here, and by RLS in SQL).
///
/// Applications are grouped by stage (inquiry → applied → test →
/// interview → waitlisted / accepted / rejected), filterable by stage
/// chips + search, movable between stages, waitlist-orderable, and an
/// accepted application converts into a student record prefilled with
/// the next free roll in the class. Each application prints/shares as
/// an admission form PDF. Before the Phase 8 SQL runs the page shows
/// the Urdu setup message instead of crashing.
class AdmissionsPage extends StatefulWidget {
  const AdmissionsPage({super.key});

  @override
  State<AdmissionsPage> createState() => _AdmissionsPageState();
}

class _AdmissionsPageState extends State<AdmissionsPage> {
  final AdmissionsRemoteDataSource _dataSource = AdmissionsRemoteDataSource();
  final TextEditingController _searchController = TextEditingController();

  bool _loading = true;
  bool _setupMissing = false;
  String? _errorMessage;
  List<AdmissionApplication> _applications = const [];
  List<AdmissionClassOption> _classes = const [];
  String? _statusFilter; // null = all, grouped
  String _search = '';
  String? _busyId;

  bool get _canManage {
    try {
      final authState = context.read<AuthBloc>().state;
      return authState is AuthenticatedState &&
          (authState.user.role.name == 'admin' ||
              authState.user.role.name == 'principal');
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final applications = await _dataSource.listApplications();
      var classes = _classes;
      try {
        classes = await _dataSource.fetchClasses();
      } catch (_) {
        // Class picker is a convenience; free text still works.
      }
      if (!mounted) return;
      setState(() {
        _applications = applications;
        _classes = classes;
        _setupMissing = false;
        _loading = false;
      });
    } on Phase8AdmissionsSetupException {
      if (!mounted) return;
      setState(() {
        _setupMissing = true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            friendlyErrorMessage(e, action: 'load admission applications');
        _loading = false;
      });
    }
  }

  void _snack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: isError ? Colors.red : null,
    ));
  }

  List<AdmissionApplication> get _visible {
    final query = _search.trim().toLowerCase();
    return _applications.where((a) {
      if (_statusFilter != null && a.status != _statusFilter) return false;
      if (query.isEmpty) return true;
      return a.applicantName.toLowerCase().contains(query) ||
          a.fatherName.toLowerCase().contains(query) ||
          a.guardianPhone.contains(query) ||
          a.desiredClassText.toLowerCase().contains(query);
    }).toList();
  }

  int _countFor(String status) =>
      _applications.where((a) => a.status == status).length;

  // -------------------------------------------------------------------------
  // Actions
  // -------------------------------------------------------------------------

  Future<void> _addOrEdit([AdmissionApplication? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ApplicationFormDialog(
        dataSource: _dataSource,
        classes: _classes,
        existing: existing,
      ),
    );
    if (saved == true) {
      _snack(existing == null
          ? 'درخواست درج ہو گئی۔\nApplication saved.'
          : 'درخواست محفوظ ہو گئی۔\nApplication updated.');
      await _load();
    }
  }

  Future<void> _moveStatus(AdmissionApplication application) async {
    final next = allowedNextStatuses(application.status);
    final chosen = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(
          '${context.tr('move_to_stage')}\n${application.applicantName}',
        ),
        children: [
          for (final status in next)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(status),
              child: Row(
                children: [
                  Icon(_statusIcon(status), color: _statusColor(status)),
                  const SizedBox(width: 12),
                  Text(admissionStatusLabel(status)),
                ],
              ),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    setState(() => _busyId = application.id);
    try {
      await _dataSource.updateStatus(application, chosen);
      _snack('حالت بدل گئی: ${admissionStatusLabel(chosen)}\nStatus updated.');
      await _load();
    } catch (e) {
      _snack(friendlyErrorMessage(e, action: 'change the status'),
          isError: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _moveInWaitlist(
      AdmissionApplication application, int direction) async {
    final order = movedWaitlistOrder(_applications, application.id, direction);
    setState(() => _busyId = application.id);
    try {
      await _dataSource.reorderWaitlist(order);
      await _load();
    } catch (e) {
      _snack(friendlyErrorMessage(e, action: 'reorder the waitlist'),
          isError: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _convert(AdmissionApplication application) async {
    final result = await showDialog<ConvertedStudent>(
      context: context,
      builder: (_) => _ConvertDialog(
        dataSource: _dataSource,
        classes: _classes,
        application: application,
      ),
    );
    if (result == null) return;
    _snack(
      'طالب علم بن گیا ہے۔ رول نمبر: ${result.rollNumber}\n'
      'Student created with roll number ${result.rollNumber}.',
    );
    await _load();
  }

  Future<void> _printForm(AdmissionApplication application,
      {required bool share}) async {
    setState(() => _busyId = application.id);
    try {
      final institution = await loadInstitutionSettingsForExport();
      final bytes = await buildAdmissionFormPdf(application, institution);
      if (share) {
        await sharePdf(bytes, 'admission_form_${application.id}.pdf');
      } else {
        await printPdf(bytes, 'Admission Form ${application.applicantName}');
      }
    } catch (e) {
      _snack(friendlyErrorMessage(e, action: 'print the admission form'),
          isError: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  // -------------------------------------------------------------------------
  // UI
  // -------------------------------------------------------------------------

  IconData _statusIcon(String status) {
    switch (status) {
      case 'applied':
        return Icons.assignment_rounded;
      case 'test':
        return Icons.quiz_rounded;
      case 'interview':
        return Icons.record_voice_over_rounded;
      case 'waitlisted':
        return Icons.hourglass_top_rounded;
      case 'accepted':
        return Icons.check_circle_rounded;
      case 'rejected':
        return Icons.cancel_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'applied':
        return Colors.blue.shade700;
      case 'test':
        return Colors.purple.shade700;
      case 'interview':
        return Colors.indigo.shade700;
      case 'waitlisted':
        return Colors.orange.shade800;
      case 'accepted':
        return Colors.green.shade700;
      case 'rejected':
        return Colors.red.shade700;
      default:
        return Colors.teal.shade700;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('admissions')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: context.tr('refresh'),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      floatingActionButton: _canManage && !_setupMissing
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.person_add_rounded),
              label: Text(context.tr('new_application')),
              onPressed: _loading ? null : () => _addOrEdit(),
            )
          : null,
      body: !_canManage
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  context.tr('admissions_admin_only'),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _loading
              ? const Center(child: CircularProgressIndicator())
              : _setupMissing
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.info_outline_rounded, size: 40),
                            const SizedBox(height: 12),
                            const Text(
                              phase8AdmissionsSetupUrdu,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              phase8AdmissionsSetupEnglish,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(context.tr('retry')),
                              onPressed: _load,
                            ),
                          ],
                        ),
                      ),
                    )
                  : _errorMessage != null
                      ? AppErrorWidget(message: _errorMessage!, onRetry: _load)
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                            children: [
                              TextField(
                                controller: _searchController,
                                decoration: InputDecoration(
                                  hintText: context.tr('search'),
                                  prefixIcon: const Icon(Icons.search_rounded),
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                ),
                                onChanged: (value) =>
                                    setState(() => _search = value),
                              ),
                              const SizedBox(height: 12),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    ChoiceChip(
                                      label: Text(
                                          '${context.tr('all')} (${_applications.length})'),
                                      selected: _statusFilter == null,
                                      onSelected: (_) =>
                                          setState(() => _statusFilter = null),
                                    ),
                                    for (final status in admissionStatuses) ...[
                                      const SizedBox(width: 8),
                                      ChoiceChip(
                                        label: Text(
                                            '${admissionStatusLabel(status)} (${_countFor(status)})'),
                                        selected: _statusFilter == status,
                                        onSelected: (_) => setState(
                                            () => _statusFilter = status),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (_visible.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(32),
                                  child: Center(
                                    child: Text(
                                      context.tr('no_applications'),
                                      style: TextStyle(
                                          color: Colors.grey.shade600),
                                    ),
                                  ),
                                )
                              else if (_statusFilter == null)
                                ..._buildGrouped(theme)
                              else
                                ..._visible
                                    .map((a) => _buildCard(context, theme, a)),
                            ],
                          ),
                        ),
    );
  }

  List<Widget> _buildGrouped(ThemeData theme) {
    final groups = groupByStatus(_visible);
    final widgets = <Widget>[];
    for (final entry in groups.entries) {
      widgets.add(Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Row(
          children: [
            Icon(_statusIcon(entry.key),
                color: _statusColor(entry.key), size: 20),
            const SizedBox(width: 8),
            Text(
              '${admissionStatusLabel(entry.key)} (${entry.value.length})',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ));
      widgets.addAll(entry.value.map((a) => _buildCard(context, theme, a)));
    }
    return widgets;
  }

  Widget _buildCard(
      BuildContext context, ThemeData theme, AdmissionApplication a) {
    final busy = _busyId == a.id;
    final details = <String>[
      if (a.fatherName.isNotEmpty)
        '${context.tr('father_name')}: ${a.fatherName}',
      if (a.guardianPhone.isNotEmpty) a.guardianPhone,
      if (a.classLabel.isNotEmpty)
        '${context.tr('desired_class')}: ${a.classLabel}',
      if (a.dateOfBirth != null)
        'DOB: ${a.dateOfBirth!.day}/${a.dateOfBirth!.month}/${a.dateOfBirth!.year}',
      if (a.previousSchool.isNotEmpty)
        '${context.tr('previous_school')}: ${a.previousSchool}',
      if (a.notes.isNotEmpty) a.notes,
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 1.5,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: _statusColor(a.status).withAlpha(25),
                  child: Icon(_statusIcon(a.status),
                      color: _statusColor(a.status)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.applicantName,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (details.isNotEmpty)
                        Text(
                          details.join(' • '),
                          style: TextStyle(
                              color: Colors.grey.shade700, fontSize: 13),
                        ),
                    ],
                  ),
                ),
                if (a.status == 'waitlisted' && a.waitlistPosition != null)
                  Chip(
                    label: Text('#${a.waitlistPosition}'),
                    backgroundColor: Colors.orange.shade100,
                    visualDensity: VisualDensity.compact,
                  ),
                if (a.isConverted)
                  Chip(
                    label: Text(context.tr('converted')),
                    backgroundColor: Colors.green.shade100,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (!a.isConverted)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                    label: Text(context.tr('move_to_stage')),
                    onPressed: busy ? null : () => _moveStatus(a),
                  ),
                if (a.status == 'waitlisted' && !a.isConverted) ...[
                  IconButton(
                    icon: const Icon(Icons.arrow_upward_rounded),
                    tooltip: context.tr('waitlist_up'),
                    onPressed: busy ? null : () => _moveInWaitlist(a, -1),
                  ),
                  IconButton(
                    icon: const Icon(Icons.arrow_downward_rounded),
                    tooltip: context.tr('waitlist_down'),
                    onPressed: busy ? null : () => _moveInWaitlist(a, 1),
                  ),
                ],
                if (a.canConvert)
                  FilledButton.icon(
                    icon: const Icon(Icons.school_rounded, size: 18),
                    label: Text(context.tr('convert_to_student')),
                    onPressed: busy ? null : () => _convert(a),
                  ),
                if (a.isConverted)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.person_rounded, size: 18),
                    label: Text(context.tr('view_student')),
                    onPressed: () => context.pushNamed(
                      RouteNames.studentProfile,
                      pathParameters: {'id': a.convertedStudentId!},
                    ),
                  ),
                PopupMenuButton<String>(
                  tooltip: context.tr('admissions'),
                  enabled: !busy,
                  onSelected: (value) {
                    if (value == 'edit') _addOrEdit(a);
                    if (value == 'print') _printForm(a, share: false);
                    if (value == 'share') _printForm(a, share: true);
                  },
                  itemBuilder: (_) => [
                    if (!a.isConverted)
                      PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          leading: const Icon(Icons.edit_rounded),
                          title: Text(context.tr('edit')),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    PopupMenuItem(
                      value: 'print',
                      child: ListTile(
                        leading: const Icon(Icons.print_rounded),
                        title: Text(context.tr('print_admission_form')),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'share',
                      child: ListTile(
                        leading: const Icon(Icons.share_rounded),
                        title: Text(context.tr('share_admission_form')),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add / edit application
// ---------------------------------------------------------------------------

class _ApplicationFormDialog extends StatefulWidget {
  final AdmissionsRemoteDataSource dataSource;
  final List<AdmissionClassOption> classes;
  final AdmissionApplication? existing;

  const _ApplicationFormDialog({
    required this.dataSource,
    required this.classes,
    this.existing,
  });

  @override
  State<_ApplicationFormDialog> createState() => _ApplicationFormDialogState();
}

class _ApplicationFormDialogState extends State<_ApplicationFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _father;
  late final TextEditingController _phone;
  late final TextEditingController _classText;
  late final TextEditingController _previousSchool;
  late final TextEditingController _notes;
  String? _classId;
  DateTime? _dateOfBirth;
  String _status = 'inquiry';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.applicantName ?? '');
    _father = TextEditingController(text: e?.fatherName ?? '');
    _phone = TextEditingController(text: e?.guardianPhone ?? '');
    _classText = TextEditingController(text: e?.desiredClassText ?? '');
    _previousSchool = TextEditingController(text: e?.previousSchool ?? '');
    _notes = TextEditingController(text: e?.notes ?? '');
    _classId = e?.desiredClassId;
    if (_classId != null && !widget.classes.any((c) => c.id == _classId)) {
      _classId = null;
    }
    _dateOfBirth = e?.dateOfBirth;
    _status = e?.status ?? 'inquiry';
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _father,
      _phone,
      _classText,
      _previousSchool,
      _notes
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(now.year - 6),
      firstDate: DateTime(now.year - 30),
      lastDate: now,
    );
    if (picked != null) setState(() => _dateOfBirth = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final existing = widget.existing;
      if (existing == null) {
        await widget.dataSource.createApplication(
          applicantName: _name.text,
          fatherName: _father.text,
          guardianPhone: _phone.text,
          desiredClassId: _classId,
          desiredClassText: _classText.text,
          dateOfBirth: _dateOfBirth,
          previousSchool: _previousSchool.text,
          status: _status,
          notes: _notes.text,
        );
      } else {
        await widget.dataSource.updateApplicationDetails(
          existing,
          applicantName: _name.text,
          fatherName: _father.text,
          guardianPhone: _phone.text,
          desiredClassId: _classId,
          desiredClassText: _classText.text,
          dateOfBirth: _dateOfBirth,
          previousSchool: _previousSchool.text,
          notes: _notes.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() =>
            _error = friendlyErrorMessage(e, action: 'save the application'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        enabled: !_busy,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: required
            ? (value) => (value == null || value.trim().isEmpty)
                ? context.tr('required_field')
                : null
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;
    return AlertDialog(
      title: Text(isNew
          ? context.tr('new_application')
          : context.tr('edit_application')),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _field(_name, context.tr('applicant_name'), required: true),
                _field(_father, context.tr('father_name')),
                _field(_phone, context.tr('guardian_phone'),
                    keyboardType: TextInputType.phone),
                if (widget.classes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<String?>(
                      initialValue: _classId,
                      decoration: InputDecoration(
                        labelText: context.tr('desired_class'),
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(context.tr('select')),
                        ),
                        for (final c in widget.classes)
                          DropdownMenuItem<String?>(
                            value: c.id,
                            child: Text(c.name),
                          ),
                      ],
                      onChanged: _busy
                          ? null
                          : (value) {
                              setState(() {
                                _classId = value;
                                final match = widget.classes
                                    .where((c) => c.id == value)
                                    .firstOrNull;
                                if (match != null) {
                                  _classText.text = match.name;
                                }
                              });
                            },
                    ),
                  ),
                _field(_classText, context.tr('desired_class_text')),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today_rounded),
                    label: Text(_dateOfBirth == null
                        ? context.tr('date_of_birth')
                        : '${context.tr('date_of_birth')}: '
                            '${_dateOfBirth!.day}/${_dateOfBirth!.month}/${_dateOfBirth!.year}'),
                    onPressed: _busy ? null : _pickDob,
                  ),
                ),
                _field(_previousSchool, context.tr('previous_school')),
                if (isNew)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<String>(
                      initialValue: _status,
                      decoration: InputDecoration(
                        labelText: context.tr('status'),
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        for (final status in admissionStatuses)
                          DropdownMenuItem(
                            value: status,
                            child: Text(admissionStatusLabel(status)),
                          ),
                      ],
                      onChanged: _busy
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _status = value);
                              }
                            },
                    ),
                  ),
                _field(_notes, context.tr('remarks')),
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.tr('save')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Convert accepted application → student
// ---------------------------------------------------------------------------

class _ConvertDialog extends StatefulWidget {
  final AdmissionsRemoteDataSource dataSource;
  final List<AdmissionClassOption> classes;
  final AdmissionApplication application;

  const _ConvertDialog({
    required this.dataSource,
    required this.classes,
    required this.application,
  });

  @override
  State<_ConvertDialog> createState() => _ConvertDialogState();
}

class _ConvertDialogState extends State<_ConvertDialog> {
  final TextEditingController _roll = TextEditingController();
  final TextEditingController _classText = TextEditingController();
  String? _classId;
  String _suggestedRoll = '';
  bool _loadingRoll = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final a = widget.application;
    _classId = a.desiredClassId;
    if (_classId != null && !widget.classes.any((c) => c.id == _classId)) {
      _classId = null;
    }
    _classText.text = a.desiredClassText;
    _suggestRoll();
  }

  @override
  void dispose() {
    _roll.dispose();
    _classText.dispose();
    super.dispose();
  }

  String get _className {
    final match = widget.classes.where((c) => c.id == _classId).firstOrNull;
    return match?.name ?? _classText.text.trim();
  }

  Future<void> _suggestRoll() async {
    setState(() => _loadingRoll = true);
    try {
      final rolls = await widget.dataSource.fetchRolls(
        classId: _classId,
        className: _className,
      );
      final suggested = nextFreeRoll(
        classRolls: rolls.classRolls,
        allRolls: rolls.allRolls,
      );
      if (!mounted) return;
      setState(() {
        _suggestedRoll = suggested;
        _roll.text = suggested;
        _loadingRoll = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingRoll = false;
        _error = friendlyErrorMessage(e, action: 'find the next roll number');
      });
    }
  }

  Future<void> _convert() async {
    if (_roll.text.trim().isEmpty) {
      setState(() => _error = context.tr('required_field'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.dataSource.convertToStudent(
        widget.application,
        rollNumber: _roll.text,
        classId: _classId,
        className: _className,
        autoRoll: _roll.text.trim() == _suggestedRoll,
      );
      if (mounted) Navigator.of(context).pop(result);
    } catch (e) {
      if (mounted) {
        setState(() =>
            _error = friendlyErrorMessage(e, action: 'convert to a student'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.application;
    return AlertDialog(
      title: Text(context.tr('convert_to_student')),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                a.applicantName,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                [
                  if (a.fatherName.isNotEmpty) a.fatherName,
                  if (a.guardianPhone.isNotEmpty) a.guardianPhone,
                  if (a.previousSchool.isNotEmpty) a.previousSchool,
                ].join(' • '),
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 16),
              if (widget.classes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DropdownButtonFormField<String?>(
                    initialValue: _classId,
                    decoration: InputDecoration(
                      labelText: context.tr('class'),
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(context.tr('select')),
                      ),
                      for (final c in widget.classes)
                        DropdownMenuItem<String?>(
                          value: c.id,
                          child: Text(c.name),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) {
                            setState(() {
                              _classId = value;
                              final match = widget.classes
                                  .where((c) => c.id == value)
                                  .firstOrNull;
                              if (match != null) _classText.text = match.name;
                            });
                            _suggestRoll();
                          },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _classText,
                  enabled: !_busy,
                  decoration: InputDecoration(
                    labelText: context.tr('desired_class_text'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              TextField(
                controller: _roll,
                enabled: !_busy && !_loadingRoll,
                decoration: InputDecoration(
                  labelText: context.tr('roll_number'),
                  helperText: context.tr('next_free_roll_hint'),
                  border: const OutlineInputBorder(),
                  suffixIcon: _loadingRoll
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(context.tr('cancel')),
        ),
        FilledButton.icon(
          icon: const Icon(Icons.school_rounded, size: 18),
          label: Text(context.tr('convert_to_student')),
          onPressed: _busy || _loadingRoll ? null : _convert,
        ),
      ],
    );
  }
}
