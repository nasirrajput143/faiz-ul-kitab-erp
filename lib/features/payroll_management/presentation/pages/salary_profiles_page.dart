import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_depth_widgets.dart';
import 'package:faiz_ul_kitab/features/payroll_management/data/datasources/payroll_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/payroll_management/domain/entities/payroll.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';

/// Phase 6b: salary profiles per teacher (admin/principal manage;
/// accountant read-only). Basic is prefilled from
/// teachers.salary_basic (Phase 6a) when a profile is first created.
class SalaryProfilesPage extends StatefulWidget {
  const SalaryProfilesPage({super.key});

  @override
  State<SalaryProfilesPage> createState() => _SalaryProfilesPageState();
}

class _SalaryProfilesPageState extends State<SalaryProfilesPage> {
  final _payroll = PayrollRemoteDataSource();

  bool _loading = true;
  bool _setupMissing = false;
  String? _error;
  List<TeacherModel> _teachers = const [];
  List<SalaryProfile> _profiles = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _teachers = await TeacherRemoteDataSourceImpl().getTeachers();
      try {
        _profiles = await _payroll.getSalaryProfiles();
        _setupMissing = false;
      } on Phase6bSetupException {
        _profiles = const [];
        _setupMissing = true;
      }
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  SalaryProfile? _profileFor(String teacherId) {
    for (final profile in _profiles) {
      if (profile.teacherId == teacherId) return profile;
    }
    return null;
  }

  Future<void> _editProfile(TeacherModel teacher) async {
    final existing = _profileFor(teacher.id);
    final formKey = GlobalKey<FormState>();
    final basicController = TextEditingController(
      text: amountText(existing?.basic ?? teacher.salaryBasic ?? 0),
    );
    final allowanceRows =
        <({TextEditingController name, TextEditingController amount})>[
      for (final row in existing?.allowances ?? const <AmountRow>[])
        (
          name: TextEditingController(text: row.name),
          amount: TextEditingController(text: amountText(row.amount)),
        ),
    ];
    final deductionRows =
        <({TextEditingController name, TextEditingController amount})>[
      for (final row in existing?.deductions ?? const <AmountRow>[])
        (
          name: TextEditingController(text: row.name),
          amount: TextEditingController(text: amountText(row.amount)),
        ),
    ];
    var isActive = existing?.isActive ?? true;

    List<AmountRow> readRows(
            List<({TextEditingController name, TextEditingController amount})>
                rows) =>
        [
          for (final row in rows)
            if (row.name.text.trim().isNotEmpty &&
                (parseAmount(row.amount.text) ?? 0) > 0)
              AmountRow(
                name: row.name.text.trim(),
                amount: parseAmount(row.amount.text)!,
              ),
        ];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Widget rowsEditor(
            String title,
            List<({TextEditingController name, TextEditingController amount})>
                rows,
          ) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(title,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      tooltip: 'Add row',
                      onPressed: () => setDialogState(() => rows.add((
                            name: TextEditingController(),
                            amount: TextEditingController(),
                          ))),
                    ),
                  ],
                ),
                for (var i = 0; i < rows.length; i++)
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: rows[i].name,
                          decoration:
                              const InputDecoration(labelText: 'Name / نام'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: rows[i].amount,
                          decoration:
                              const InputDecoration(labelText: 'Amount / رقم'),
                          keyboardType: TextInputType.number,
                          validator: (value) => optionalAmountValidator(value),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline_rounded,
                            color: Colors.red),
                        onPressed: () => setDialogState(() => rows.removeAt(i)),
                      ),
                    ],
                  ),
              ],
            );
          }

          return AlertDialog(
            title: Text('Salary Profile — ${teacher.name}'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: basicController,
                      decoration: const InputDecoration(
                          labelText: 'Basic salary (PKR) / بنیادی تنخواہ'),
                      keyboardType: TextInputType.number,
                      validator: (value) =>
                          optionalAmountValidator(value, label: 'basic'),
                    ),
                    const SizedBox(height: 12),
                    rowsEditor('Allowances / الاؤنسز', allowanceRows),
                    const SizedBox(height: 12),
                    rowsEditor('Deductions / کٹوتیاں', deductionRows),
                    SwitchListTile(
                      title: const Text('Active / فعال'),
                      value: isActive,
                      onChanged: (value) =>
                          setDialogState(() => isActive = value),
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
                  if (!(formKey.currentState?.validate() ?? false)) return;
                  Navigator.of(dialogContext).pop(true);
                },
                child: const Text('Save / محفوظ کریں'),
              ),
            ],
          );
        },
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _payroll.saveSalaryProfile(
        id: existing?.id,
        teacherId: teacher.id,
        basic: parseAmount(basicController.text) ?? 0,
        allowances: readRows(allowanceRows),
        deductions: readRows(deductionRows),
        isActive: isActive,
      );
      if (!mounted) return;
      showSuccessSnackBar(
          context, 'Salary profile saved. / تنخواہ پروفائل محفوظ ہو گئی۔');
      await _load();
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, e, action: 'save salary profile');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = canManagePayroll(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Salary Profiles / تنخواہ پروفائلز'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _setupMissing
              ? Phase6bSetupState(onRetry: _load)
              : _error != null
                  ? AppErrorWidget(message: _error!, onRetry: _load)
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (!canManage) ...[
                          const Card(
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: Text(
                                'Read-only: salary profiles are managed by '
                                'admin/principal. / صرف دیکھ سکتے ہیں۔',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        for (final teacher in _teachers)
                          Builder(builder: (itemContext) {
                            final profile = _profileFor(teacher.id);
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                leading: Icon(
                                  Icons.badge_rounded,
                                  color: profile != null && profile.isActive
                                      ? Colors.teal
                                      : Colors.grey,
                                ),
                                title: Text(
                                  teacher.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  profile == null
                                      ? 'No salary profile'
                                          '${teacher.salaryBasic != null ? ' • basic on record ${formatPkr(teacher.salaryBasic!)}' : ''}'
                                      : [
                                          'Basic ${formatPkr(profile.basic)}',
                                          if (profile.allowancesTotal > 0)
                                            '+ allowances ${formatPkr(profile.allowancesTotal)}',
                                          if (profile.deductionsTotal > 0)
                                            '- deductions ${formatPkr(profile.deductionsTotal)}',
                                          if (!profile.isActive)
                                            'Inactive / غیر فعال',
                                        ].join(' • '),
                                ),
                                trailing: canManage
                                    ? IconButton(
                                        icon: Icon(profile == null
                                            ? Icons.add_rounded
                                            : Icons.edit_rounded),
                                        tooltip: profile == null
                                            ? 'Create profile'
                                            : 'Edit profile',
                                        onPressed: () => _editProfile(teacher),
                                      )
                                    : null,
                              ),
                            );
                          }),
                      ],
                    ),
    );
  }
}
