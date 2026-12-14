import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/datasources/calendar_leave_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/leave_application_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/domain/calendar_leave_logic.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/presentation/calendar_leave_ui.dart';

/// Leave applications.
///
/// admin/principal: All/Pending/Approved/Rejected tabs, apply on
/// behalf of any student/teacher (search-select), approve/reject
/// with a note. teacher/student/parent: their own (or their linked
/// children's) applications and an apply form for themself/child —
/// resolved via teachers.user_id / students.user_id / parent_links;
/// when the login is not linked to a record the page says so honestly
/// instead of guessing. Overlap with a pending/approved application
/// for the same person is blocked (see hasOverlap).
///
/// Route suggestion for the coordinator: '/leave', roles
/// admin/principal/teacher/student/parent (not accountant).
/// Before supabase/phase7_operations.sql runs, shows the Urdu+EN
/// setup message instead of crashing.
class LeaveApplicationsPage extends StatefulWidget {
  final CalendarLeaveRemoteDataSource? dataSource;

  const LeaveApplicationsPage({super.key, this.dataSource});

  @override
  State<LeaveApplicationsPage> createState() => _LeaveApplicationsPageState();
}

class _LeaveApplicationsPageState extends State<LeaveApplicationsPage> {
  late final CalendarLeaveRemoteDataSource _dataSource =
      widget.dataSource ?? CalendarLeaveRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  List<LeaveApplicationModel> _applications = [];
  String _role = '';
  String? _userId;
  String _statusFilter = 'all';
  SelfLeaveTarget? _selfTarget;

  bool get _isManager => isAdminOrPrincipal(_role);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final auth = currentRoleAndUserId(context);
      _role = auth.role;
      _userId = auth.userId ?? _dataSource.currentUserId;

      final applications = await _dataSource.getLeaveApplications();

      // Non-managers see only their own / their children's
      // applications. RLS already scopes the read; this client filter
      // also covers applications an admin filed for them (applicant
      // is the admin, person is them/their child).
      SelfLeaveTarget? selfTarget;
      var visible = applications;
      if (!_isManager) {
        selfTarget = await _dataSource.resolveSelfLeaveTarget(
          role: _role,
          userId: _userId ?? '',
        );
        final myPersonIds = selfTarget.options.map((o) => o.id).toSet();
        visible = applications.where((a) {
          if (_userId != null && a.applicantUserId == _userId) return true;
          return a.personId != null && myPersonIds.contains(a.personId);
        }).toList();
      }

      if (!mounted) return;
      setState(() {
        _applications = visible;
        _selfTarget = selfTarget;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            friendlyErrorMessage(e, action: 'load leave applications');
        _isLoading = false;
      });
    }
  }

  Future<void> _openApplyDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ApplyLeaveDialog(
        dataSource: _dataSource,
        isManager: _isManager,
        selfTarget: _selfTarget,
        applicantUserId: _userId,
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _decide(LeaveApplicationModel application, String status) async {
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(status == 'approved'
            ? 'Approve Leave? / رخصت منظور کریں؟'
            : 'Reject Leave? / رخصت مسترد کریں؟'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${application.personName ?? 'Applicant'} — '
              '${displayDate(application.startDate)} to '
              '${displayDate(application.endDate)}',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Note (optional) / نوٹ',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel / منسوخ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: status == 'approved'
                  ? Colors.green.shade700
                  : Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            child: Text(
                status == 'approved' ? 'Approve / منظور' : 'Reject / مسترد'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _dataSource.decideLeaveApplication(
        id: application.id,
        status: status,
        approverNote: noteController.text.trim().isEmpty
            ? null
            : noteController.text.trim(),
        decidedBy: _userId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(status == 'approved'
              ? 'Leave approved. / رخصت منظور ہو گئی۔'
              : 'Leave rejected. / رخصت مسترد ہو گئی۔'),
          backgroundColor: Colors.green,
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(friendlyErrorMessage(e, action: 'decide leave application')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canApply = _errorMessage == null &&
        (_isManager || (_selfTarget?.isResolved ?? false));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Leave Applications / رخصت کی درخواستیں'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تازہ کاری',
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: canApply
          ? FloatingActionButton.extended(
              onPressed: _openApplyDialog,
              icon: const Icon(Icons.post_add_rounded),
              label: const Text('Apply Leave / رخصت کی درخواست'),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(message: _errorMessage!, onRetry: _load)
              : _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final filtered = filterLeaveByStatus(_applications, _statusFilter);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_isManager &&
              _selfTarget != null &&
              !_selfTarget!.isResolved) ...[
            Card(
              color: Colors.amber.shade50,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded,
                        color: Colors.amber.shade900),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'آپ کا اکاؤنٹ ابھی کسی طالب علم/استاد ریکارڈ سے '
                        'منسلک نہیں ہے، اس لیے رخصت کی درخواست نہیں دی جا سکتی۔\n'
                        '${_selfTarget!.unresolvedReason ?? ''}',
                        style: const TextStyle(height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip('All / تمام', 'all'),
                const SizedBox(width: 6),
                _filterChip('Pending / زیرِ غور', 'pending',
                    color: Colors.amber.shade900),
                const SizedBox(width: 6),
                _filterChip('Approved / منظور', 'approved',
                    color: Colors.green.shade700),
                const SizedBox(width: 6),
                _filterChip('Rejected / مسترد', 'rejected',
                    color: Colors.red.shade700),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    Icon(Icons.event_note_rounded,
                        size: 48, color: Colors.grey.shade400),
                    const SizedBox(height: 12),
                    const Text(
                      'No leave applications found.',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'کوئی درخواست موجود نہیں۔',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final application in filtered) ...[
              _LeaveCard(
                application: application,
                canDecide: _isManager && application.isPending,
                onApprove: () => _decide(application, 'approved'),
                onReject: () => _decide(application, 'rejected'),
              ),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 72),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String value, {Color? color}) {
    final isSelected = _statusFilter == value;
    final activeColor = color ?? AppColors.primary;
    final count = filterLeaveByStatus(_applications, value).length;
    return FilterChip(
      label: Text('$label ($count)'),
      labelStyle: TextStyle(
        fontSize: 11,
        color: isSelected ? Colors.white : (color ?? Colors.black87),
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      selected: isSelected,
      selectedColor: activeColor,
      backgroundColor: Colors.grey.shade100,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      onSelected: (_) => setState(() => _statusFilter = value),
    );
  }
}

class _LeaveCard extends StatelessWidget {
  final LeaveApplicationModel application;
  final bool canDecide;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _LeaveCard({
    required this.application,
    required this.canDecide,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = leaveStatusColor(application.status);
    final personLabel = application.personName ??
        (application.personType == 'teacher'
            ? 'Teacher / استاد'
            : 'Student / طالب علم');
    final range = isSameDay(application.startDate, application.endDate)
        ? displayDate(application.startDate)
        : '${displayDate(application.startDate)} – ${displayDate(application.endDate)}';
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1.5,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    leaveStatusLabel(application.status),
                    style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 11),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    leaveTypeLabel(application.leaveType),
                    style: TextStyle(
                        color: Colors.grey.shade800,
                        fontWeight: FontWeight.w600,
                        fontSize: 11),
                  ),
                ),
                const Spacer(),
                Icon(
                  application.personType == 'teacher'
                      ? Icons.badge_rounded
                      : Icons.school_rounded,
                  size: 18,
                  color: Colors.grey.shade600,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              personLabel,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.event_rounded,
                    size: 15, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(range,
                    style:
                        TextStyle(color: Colors.grey.shade700, fontSize: 12)),
              ],
            ),
            if (application.reason.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(application.reason, style: theme.textTheme.bodyMedium),
            ],
            if (application.approverNote != null &&
                application.approverNote!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Note / نوٹ: ${application.approverNote}',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
            ],
            if (canDecide) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: onApprove,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Approve / منظور'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onReject,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Reject / مسترد'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Apply-leave dialog. Managers pick any student/teacher with search;
/// teacher/student/parent pick from their resolved self/children.
class _ApplyLeaveDialog extends StatefulWidget {
  final CalendarLeaveRemoteDataSource dataSource;
  final bool isManager;
  final SelfLeaveTarget? selfTarget;
  final String? applicantUserId;

  const _ApplyLeaveDialog({
    required this.dataSource,
    required this.isManager,
    required this.selfTarget,
    required this.applicantUserId,
  });

  @override
  State<_ApplyLeaveDialog> createState() => _ApplyLeaveDialogState();
}

class _ApplyLeaveDialogState extends State<_ApplyLeaveDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  final _searchController = TextEditingController();

  String _personType = 'student';
  LeavePersonOption? _selectedPerson;
  List<LeavePersonOption> _pickerOptions = [];
  bool _loadingPicker = false;
  String? _pickerError;

  String _leaveType = 'sick';
  DateTime _startDate = dateOnly(DateTime.now());
  DateTime _endDate = dateOnly(DateTime.now());
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.isManager) {
      _loadPicker();
    } else {
      final options = widget.selfTarget?.options ?? const [];
      if (options.length == 1) _selectedPerson = options.first;
      if (options.isNotEmpty) _personType = options.first.personType;
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPicker() async {
    setState(() {
      _loadingPicker = true;
      _pickerError = null;
    });
    try {
      final options = _personType == 'teacher'
          ? await widget.dataSource.listTeachersForPicker()
          : await widget.dataSource.listStudentsForPicker();
      if (!mounted) return;
      setState(() {
        _pickerOptions = options;
        _loadingPicker = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pickerError = friendlyErrorMessage(e, action: 'load people list');
        _loadingPicker = false;
      });
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) _endDate = _startDate;
      } else {
        _endDate = picked;
        if (_endDate.isBefore(_startDate)) _startDate = _endDate;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final person = _selectedPerson;
    if (person == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a person. / براہ کرم فرد منتخب کریں۔'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.dataSource.createLeaveApplication(
        LeaveApplicationModel(
          id: '',
          personType: person.personType,
          studentId: person.personType == 'student' ? person.id : null,
          teacherId: person.personType == 'teacher' ? person.id : null,
          applicantUserId:
              widget.applicantUserId ?? widget.dataSource.currentUserId,
          leaveType: _leaveType,
          startDate: _startDate,
          endDate: _endDate,
          reason: _reasonController.text.trim(),
          status: 'pending',
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'apply for leave')),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Apply Leave / رخصت کی درخواست'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.isManager) ...[
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'student',
                      label: Text('Student / طالب علم'),
                      icon: Icon(Icons.school_rounded, size: 16),
                    ),
                    ButtonSegment(
                      value: 'teacher',
                      label: Text('Teacher / استاد'),
                      icon: Icon(Icons.badge_rounded, size: 16),
                    ),
                  ],
                  selected: {_personType},
                  onSelectionChanged: (set) {
                    setState(() {
                      _personType = set.first;
                      _selectedPerson = null;
                      _searchController.clear();
                    });
                    _loadPicker();
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  decoration: const InputDecoration(
                    labelText: 'Search name or roll/employee # / تلاش',
                    prefixIcon: Icon(Icons.search_rounded),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                _buildManagerPicker(),
              ] else
                _buildSelfPicker(),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _leaveType,
                decoration: const InputDecoration(
                  labelText: 'Leave Type / رخصت کی قسم',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final type in LeaveApplicationModel.leaveTypes)
                    DropdownMenuItem(
                        value: type, child: Text(leaveTypeLabel(type))),
                ],
                onChanged: (v) => setState(() => _leaveType = v ?? 'other'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(isStart: true),
                      icon: const Icon(Icons.event_rounded, size: 16),
                      label: Text('From ${displayDate(_startDate)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(isStart: false),
                      icon: const Icon(Icons.event_rounded, size: 16),
                      label: Text('To ${displayDate(_endDate)}'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _reasonController,
                decoration: const InputDecoration(
                  labelText: 'Reason / وجہ',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Reason is required. / وجہ ضروری ہے۔'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel / منسوخ'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: Text(_saving ? 'Saving...' : 'Submit / جمع کریں'),
        ),
      ],
    );
  }

  Widget _buildManagerPicker() {
    if (_loadingPicker) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_pickerError != null) {
      return Text(_pickerError!,
          style: TextStyle(color: Colors.red.shade700, fontSize: 13));
    }
    final query = _searchController.text.trim().toLowerCase();
    final filtered = _pickerOptions
        .where((o) =>
            query.isEmpty ||
            o.name.toLowerCase().contains(query) ||
            o.code.toLowerCase().contains(query))
        .take(30)
        .toList();
    if (filtered.isEmpty) {
      return const Text(
        'No matching person found. / کوئی فرد نہیں ملا۔',
        style: TextStyle(color: Colors.grey),
      );
    }
    return Container(
      constraints: const BoxConstraints(maxHeight: 220),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: filtered.length,
        itemBuilder: (context, index) {
          final option = filtered[index];
          final selected = _selectedPerson?.id == option.id;
          return ListTile(
            dense: true,
            leading: Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? AppColors.primary : Colors.grey,
            ),
            title: Text(option.label),
            selected: selected,
            onTap: () => setState(() => _selectedPerson = option),
          );
        },
      ),
    );
  }

  Widget _buildSelfPicker() {
    final options = widget.selfTarget?.options ?? const <LeavePersonOption>[];
    if (options.isEmpty) {
      return Text(
        widget.selfTarget?.unresolvedReason ??
            'Your login is not linked to a record yet.',
        style: TextStyle(color: Colors.red.shade700),
      );
    }
    if (options.length == 1) {
      return InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Applying for / کس کے لیے',
          border: OutlineInputBorder(),
        ),
        child: Text(options.first.label),
      );
    }
    // Parent with several linked children.
    return DropdownButtonFormField<String>(
      value: _selectedPerson?.id,
      decoration: const InputDecoration(
        labelText: 'Child / بچہ منتخب کریں',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final option in options)
          DropdownMenuItem(value: option.id, child: Text(option.label)),
      ],
      onChanged: (id) => setState(() {
        _selectedPerson = options.firstWhere((o) => o.id == id);
      }),
      validator: (v) =>
          v == null ? 'Please select a child. / بچہ منتخب کریں۔' : null,
    );
  }
}
