import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';
import 'package:faiz_ul_kitab/features/timetable/data/datasources/timetable_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';
import 'package:faiz_ul_kitab/core/photos/photo_service.dart';
import 'package:faiz_ul_kitab/core/export/id_cert_actions.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/person_avatar.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';
import 'package:faiz_ul_kitab/features/documents/presentation/widgets/documents_section.dart';

class TeacherProfilePage extends StatefulWidget {
  final String teacherId;
  final Teacher? initialTeacher;

  const TeacherProfilePage({
    super.key,
    required this.teacherId,
    this.initialTeacher,
  });

  @override
  State<TeacherProfilePage> createState() => _TeacherProfilePageState();
}

class _TeacherProfilePageState extends State<TeacherProfilePage> {
  final TeacherRemoteDataSource _teacherDataSource =
      TeacherRemoteDataSourceImpl();
  final TimetableRemoteDataSource _timetableDataSource =
      TimetableRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  Teacher? _teacher;
  List<TimetableModel> _schedule = [];
  bool _canManageStatus = false;
  bool _isUpdatingStatus = false;
  bool _isUploadingPhoto = false;
  final PhotoService _photoService = PhotoService();

  @override
  void initState() {
    super.initState();
    _loadTeacherData();
  }

  Future<void> _loadTeacherData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // Activate/deactivate is admin/principal only. AuthBloc may be absent
    // in standalone/test harnesses; then the toggle simply stays hidden.
    try {
      final authState = context.read<AuthBloc>().state;
      _canManageStatus = authState is AuthenticatedState &&
          (authState.user.role.name == 'admin' ||
              authState.user.role.name == 'principal');
    } catch (_) {
      _canManageStatus = false;
    }

    try {
      // Prefer the fresh database row so status changes (and refresh)
      // are reflected; fall back to the passed-in teacher when the
      // backend is unreachable or the row is not found.
      Teacher? teacher;
      try {
        final teachers = await _teacherDataSource.getTeachers();
        for (final t in teachers) {
          if (t.id == widget.teacherId || t.employeeId == widget.teacherId) {
            teacher = t;
            break;
          }
        }
      } catch (_) {}
      teacher ??= widget.initialTeacher;

      if (teacher == null) {
        if (mounted) {
          setState(() {
            _errorMessage =
                'Teacher record not found / استاد کا ریکارڈ نہیں ملا';
            _isLoading = false;
          });
        }
        return;
      }

      _teacher = teacher;

      List<TimetableModel> scheduleList = [];
      try {
        scheduleList =
            await _timetableDataSource.getTimetableForTeacher(teacher.name);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _schedule = scheduleList;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              friendlyErrorMessage(e, action: 'load the teacher profile');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleTeacherStatus() async {
    final teacher = _teacher;
    if (teacher == null || _isUpdatingStatus) return;
    final isActive = teacher.status.toLowerCase().trim() == 'active';
    final newStatus = isActive ? 'Inactive' : 'Active';
    setState(() => _isUpdatingStatus = true);
    try {
      await _teacherDataSource.updateTeacherStatus(teacher.id, newStatus);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isActive
              ? '${teacher.name} has been deactivated.'
              : '${teacher.name} has been activated.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadTeacherData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                friendlyErrorMessage(e, action: 'update the teacher status')),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  Future<void> _changePhoto() async {
    final teacher = _teacher;
    if (teacher == null || _isUploadingPhoto) return;
    final picked = await pickProfilePhoto(context);
    if (picked == null || !mounted) return;
    setState(() => _isUploadingPhoto = true);
    try {
      final bytes = await picked.readAsBytes();
      final path = await _photoService.uploadPhoto(
        table: 'teachers',
        recordId: teacher.id,
        bytes: bytes,
      );
      if (!mounted) return;
      setState(() {
        _teacher = teacher.copyWith(photoPath: path);
        _isUploadingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo updated / تصویر اپ ڈیٹ ہو گئی'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'upload the photo')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showEditDialog() async {
    final teacher = _teacher;
    if (teacher == null) return;
    final updated = await showDialog<TeacherModel>(
      context: context,
      builder: (dialogContext) => _EditTeacherDialog(teacher: teacher),
    );
    if (updated == null || !mounted) return;
    try {
      final saved = await _teacherDataSource.updateTeacher(updated);
      if (!mounted) return;
      setState(() => _teacher = saved);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Teacher updated / استاد کا ریکارڈ اپ ڈیٹ ہو گیا'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'update the teacher')),
          backgroundColor: e is TeacherDetailsNotSavedException
              ? Colors.orange.shade800
              : Colors.red,
        ),
      );
      if (e is TeacherDetailsNotSavedException) {
        await _loadTeacherData();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_teacher?.name ?? 'Teacher Profile / استاد پروفائل'),
        actions: [
          if (_teacher != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.badge_rounded),
              tooltip: 'ID Card / شناختی کارڈ',
              onSelected: (value) =>
                  printTeacherIdCard(context, _teacher!,
                      share: value == 'share'),
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'print', child: Text('Print ID Card')),
                PopupMenuItem(
                    value: 'share', child: Text('Share ID Card')),
              ],
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: _loadTeacherData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(
                  message: _errorMessage!, onRetry: _loadTeacherData)
              : _buildTeacherProfile(context, theme),
    );
  }

  Widget _buildTeacherProfile(BuildContext context, ThemeData theme) {
    final teacher = _teacher!;
    final isActive = teacher.status.toLowerCase().trim() == 'active';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Profile Hero Header
          PortalHeroHeader(
            title: teacher.name,
            subtitle: '${teacher.designation} • ${teacher.department}',
            roleBadge: 'FACULTY / استاد محترم',
            icon: Icons.person_rounded,
          ),
          const SizedBox(height: 16),

          // Phase 6a identity row: photo (initials fallback) plus
          // photo/edit actions for admin/principal.
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  PersonAvatar(
                    name: teacher.name,
                    photoPath: teacher.photoPath,
                    radius: 32,
                    backgroundColor: theme.primaryColor.withOpacity(0.12),
                    foregroundColor: theme.primaryColor,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          teacher.name,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${teacher.designation} • ${teacher.department}',
                          style: TextStyle(
                              color: Colors.grey.shade700, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  if (_canManageStatus) ...[
                    IconButton(
                      icon: _isUploadingPhoto
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.photo_camera_rounded),
                      tooltip: 'Change Photo / تصویر بدلیں',
                      onPressed: _isUploadingPhoto ? null : _changePhoto,
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_rounded),
                      tooltip: 'Edit Teacher / ترمیم',
                      onPressed: _showEditDialog,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 2. Status & Key Metrics Card
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(18.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatColumn(
                      'Employee ID', teacher.employeeId, theme.primaryColor),
                  Container(width: 1, height: 40, color: Colors.grey.shade300),
                  _buildStatColumn('Status', teacher.status,
                      isActive ? Colors.green.shade700 : Colors.red.shade700),
                  Container(width: 1, height: 40, color: Colors.grey.shade300),
                  _buildStatColumn(
                      'Classes', '${_schedule.length} Periods', Colors.indigo),
                ],
              ),
            ),
          ),
          if (_canManageStatus) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                text: isActive
                    ? 'Deactivate Teacher / غیر فعال کریں'
                    : 'Activate Teacher / فعال کریں',
                icon:
                    isActive ? Icons.person_off_rounded : Icons.person_rounded,
                isOutlined: isActive,
                isLoading: _isUpdatingStatus,
                onPressed: _isUpdatingStatus ? null : _toggleTeacherStatus,
              ),
            ),
          ],
          const SizedBox(height: 20),

          // 3. Detailed Information Card
          Text(
            'Personal & Professional Details / تفصیلات',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 1.5,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  _buildDetailRow(
                      Icons.badge_rounded, 'Designation', teacher.designation),
                  const Divider(height: 20),
                  _buildDetailRow(Icons.account_balance_rounded, 'Department',
                      teacher.department),
                  const Divider(height: 20),
                  _buildDetailRow(
                      Icons.phone_rounded, 'Phone Number', teacher.phone),
                  const Divider(height: 20),
                  _buildDetailRow(Icons.school_rounded, 'Qualification',
                      teacher.qualification),
                  const Divider(height: 20),
                  _buildDetailRow(
                    Icons.calendar_today_rounded,
                    'Joining Date',
                    '${teacher.joiningDate.day}/${teacher.joiningDate.month}/${teacher.joiningDate.year}',
                  ),
                  // Phase 6a profile details. CNIC/salary/bank are
                  // sensitive: admin/principal only.
                  if ((teacher.address?.trim().isNotEmpty ?? false)) ...[
                    const Divider(height: 20),
                    _buildDetailRow(Icons.home_rounded, 'Address / پتہ',
                        teacher.address!.trim()),
                  ],
                  if (_canManageStatus &&
                      (teacher.cnic?.trim().isNotEmpty ?? false)) ...[
                    const Divider(height: 20),
                    _buildDetailRow(Icons.badge_rounded, 'CNIC / شناختی کارڈ',
                        teacher.cnic!.trim()),
                  ],
                  if (_canManageStatus && teacher.salaryBasic != null) ...[
                    const Divider(height: 20),
                    _buildDetailRow(
                        Icons.payments_rounded,
                        'Basic Salary / بنیادی تنخواہ',
                        formatPkr(teacher.salaryBasic!)),
                  ],
                  if (_canManageStatus &&
                      (teacher.bankName?.trim().isNotEmpty ?? false)) ...[
                    const Divider(height: 20),
                    _buildDetailRow(Icons.account_balance_rounded,
                        'Bank / بینک', teacher.bankName!.trim()),
                  ],
                  if (_canManageStatus &&
                      (teacher.bankAccount?.trim().isNotEmpty ?? false)) ...[
                    const Divider(height: 20),
                    _buildDetailRow(Icons.numbers_rounded,
                        'Bank Account / اکاؤنٹ', teacher.bankAccount!.trim()),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Phase 8B documents (admin/principal only).
          if (_canManageStatus) ...[
            DocumentsSection(
              ownerType: 'teacher',
              ownerId: teacher.id,
              ownerName: teacher.name,
              canManage: _canManageStatus,
            ),
            const SizedBox(height: 24),
          ],

          // 4. Assigned Timetable Schedule
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Weekly Teaching Schedule / تدریسی نظام الاوقات',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              TextButton.icon(
                icon: const Icon(Icons.schedule_rounded, size: 16),
                label: const Text('Full Timetable'),
                onPressed: () =>
                    context.pushNamed(RouteNames.timetableSchedule),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_schedule.isEmpty)
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.event_note_rounded,
                          size: 40, color: Colors.grey.shade400),
                      const SizedBox(height: 8),
                      Text(
                        'No specific timetable periods assigned yet.',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _schedule.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = _schedule[index];
                return Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 1,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: theme.primaryColor.withAlpha(25),
                      child:
                          Icon(Icons.class_rounded, color: theme.primaryColor),
                    ),
                    title: Text('${item.subject} (${item.department})',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                        '${item.dayOfWeek} • ${item.startTime} - ${item.endTime}'),
                    trailing: Text(item.roomNumber,
                        style: TextStyle(
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w600)),
                  ),
                );
              },
            ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, String value, Color color) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 4),
        Text(label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
      ],
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 14),
        Text(label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ),
      ],
    );
  }
}

/// Phase 6a teacher edit form (admin/principal): core fields plus
/// CNIC / salary / bank / address. Returns the edited model; the
/// profile page saves it through the datasource.
class _EditTeacherDialog extends StatefulWidget {
  final Teacher teacher;

  const _EditTeacherDialog({required this.teacher});

  @override
  State<_EditTeacherDialog> createState() => _EditTeacherDialogState();
}

class _EditTeacherDialogState extends State<_EditTeacherDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _employeeIdCtrl;
  late final TextEditingController _designationCtrl;
  late final TextEditingController _departmentCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _qualificationCtrl;
  late final TextEditingController _cnicCtrl;
  late final TextEditingController _salaryCtrl;
  late final TextEditingController _bankNameCtrl;
  late final TextEditingController _bankAccountCtrl;
  late final TextEditingController _addressCtrl;

  @override
  void initState() {
    super.initState();
    final t = widget.teacher;
    _nameCtrl = TextEditingController(text: t.name);
    _employeeIdCtrl = TextEditingController(text: t.employeeId);
    _designationCtrl = TextEditingController(text: t.designation);
    _departmentCtrl = TextEditingController(text: t.department);
    _phoneCtrl = TextEditingController(text: t.phone);
    _qualificationCtrl = TextEditingController(text: t.qualification);
    _cnicCtrl = TextEditingController(text: t.cnic ?? '');
    _salaryCtrl = TextEditingController(
        text: t.salaryBasic == null
            ? ''
            : t.salaryBasic!.toStringAsFixed(t.salaryBasic! % 1 == 0 ? 0 : 2));
    _bankNameCtrl = TextEditingController(text: t.bankName ?? '');
    _bankAccountCtrl = TextEditingController(text: t.bankAccount ?? '');
    _addressCtrl = TextEditingController(text: t.address ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _employeeIdCtrl.dispose();
    _designationCtrl.dispose();
    _departmentCtrl.dispose();
    _phoneCtrl.dispose();
    _qualificationCtrl.dispose();
    _cnicCtrl.dispose();
    _salaryCtrl.dispose();
    _bankNameCtrl.dispose();
    _bankAccountCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  String? _optionalText(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final t = widget.teacher;
    Navigator.of(context).pop(
      TeacherModel(
        id: t.id,
        name: _nameCtrl.text.trim(),
        employeeId: _employeeIdCtrl.text.trim(),
        designation: _designationCtrl.text.trim(),
        department: _departmentCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        qualification: _qualificationCtrl.text.trim(),
        joiningDate: t.joiningDate,
        status: t.status,
        cnic: _optionalText(_cnicCtrl),
        salaryBasic:
            double.tryParse(_salaryCtrl.text.trim().replaceAll(',', '')),
        bankName: _optionalText(_bankNameCtrl),
        bankAccount: _optionalText(_bankAccountCtrl),
        address: _optionalText(_addressCtrl),
        photoPath: t.photoPath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Teacher / استاد میں ترمیم'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (v) =>
                      requiredFieldValidator(v, label: 'Full name'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _employeeIdCtrl,
                  decoration: const InputDecoration(labelText: 'Employee ID'),
                  validator: (v) =>
                      requiredFieldValidator(v, label: 'Employee ID'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _designationCtrl,
                  decoration: const InputDecoration(labelText: 'Designation'),
                  validator: (v) =>
                      requiredFieldValidator(v, label: 'Designation'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _departmentCtrl,
                  decoration: const InputDecoration(labelText: 'Department'),
                  validator: (v) =>
                      requiredFieldValidator(v, label: 'Department'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                  validator: (v) => pakistaniPhoneValidator(v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _qualificationCtrl,
                  decoration: const InputDecoration(labelText: 'Qualification'),
                  validator: (v) =>
                      requiredFieldValidator(v, label: 'Qualification'),
                ),
                const Divider(height: 24),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'More Details (optional) / مزید تفصیلات',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cnicCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'CNIC / شناختی کارڈ نمبر'),
                  validator: (v) => cnicValidator(v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _salaryCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Basic Salary / بنیادی تنخواہ (PKR)'),
                  validator: (v) => optionalAmountValidator(v, label: 'salary'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _bankNameCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Bank Name / بینک'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _bankAccountCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Bank Account / بینک اکاؤنٹ'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressCtrl,
                  decoration: const InputDecoration(labelText: 'Address / پتہ'),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          icon: const Icon(Icons.save_rounded),
          label: const Text('Save Changes'),
          onPressed: _save,
        ),
      ],
    );
  }
}
