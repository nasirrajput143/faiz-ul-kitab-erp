import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_depth_widgets.dart';
import 'package:faiz_ul_kitab/features/payroll_management/data/datasources/payroll_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/payroll_management/domain/entities/payroll.dart';
import 'package:faiz_ul_kitab/features/payroll_management/domain/payroll_math.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';

/// Phase 6b payroll: monthly runs (draft -> finalized -> paid),
/// payslip adjustments (bonus, opt-in absent deduction), salary
/// advances (recovered oldest-first on finalize) and payslip PDFs.
/// Admin/principal manage; accountant read-only.
class PayrollPage extends StatefulWidget {
  const PayrollPage({super.key});

  @override
  State<PayrollPage> createState() => _PayrollPageState();
}

class _PayrollPageState extends State<PayrollPage> {
  final _payroll = PayrollRemoteDataSource();

  bool _loading = true;
  bool _setupMissing = false;
  String? _error;
  List<PayrollRun> _runs = const [];
  List<SalaryAdvance> _advances = const [];
  List<TeacherModel> _teachers = const [];

  PayrollRun? _selectedRun;
  List<Payslip> _payslips = const [];
  Map<String, int> _absentCounts = const {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({String? keepRunId}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _teachers = await TeacherRemoteDataSourceImpl().getTeachers();
      try {
        _runs = await _payroll.getRuns();
        _advances = await _payroll.getAdvances();
        _setupMissing = false;
      } on Phase6bSetupException {
        _runs = const [];
        _advances = const [];
        _setupMissing = true;
      }
      final runId = keepRunId ?? _selectedRun?.id;
      if (runId != null && !_setupMissing) {
        PayrollRun? run;
        for (final candidate in _runs) {
          if (candidate.id == runId) run = candidate;
        }
        _selectedRun = run;
        if (run != null) {
          _payslips = await _payroll.getPayslips(run.id);
          try {
            _absentCounts = await _payroll.getAbsentCounts(run.month);
          } catch (_) {
            _absentCounts = const {};
          }
        } else {
          _payslips = const [];
        }
      }
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _runAction(
    Future<void> Function() action, {
    required String successMessage,
    required String actionLabel,
  }) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      showSuccessSnackBar(context, successMessage);
      await _load();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, action: actionLabel);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _generateRun() async {
    final monthController =
        TextEditingController(text: displayMonthLabel(DateTime.now()));
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Generate Payroll / تنخواہ بنائیں'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: monthController,
            decoration: const InputDecoration(
                labelText: 'Month / مہینہ (e.g. December 2026)'),
            validator: (value) => requiredFieldValidator(value, label: 'Month'),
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
            child: const Text('Generate Draft / مسودہ بنائیں'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    PayrollRun? created;
    await _runAction(
      () async {
        created = await _payroll.generateRun(monthController.text.trim());
      },
      successMessage: 'Draft payroll generated. / مسودہ بن گیا۔',
      actionLabel: 'generate payroll',
    );
    if (created != null && mounted) {
      await _load(keepRunId: created!.id);
    }
  }

  Future<void> _confirmAndRun({
    required String title,
    required String message,
    required Future<void> Function() action,
    required String successMessage,
    required String actionLabel,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirm / تصدیق'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runAction(action,
        successMessage: successMessage, actionLabel: actionLabel);
  }

  Future<void> _adjustPayslip(Payslip payslip) async {
    final suggestedAbsent = _absentCounts[payslip.teacherId] ?? 0;
    final bonusController =
        TextEditingController(text: amountText(payslip.bonus));
    final absentController = TextEditingController(
      text: '${payslip.absentDays > 0 ? payslip.absentDays : suggestedAbsent}',
    );
    var applyAbsent = payslip.absentDeduction > 0;
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final absentDays = int.tryParse(absentController.text.trim()) ?? 0;
          final suggested =
              absentDeductionFor(basic: payslip.basic, absentDays: absentDays);
          return AlertDialog(
            title: Text('Adjust Payslip — ${payslip.teacherName}'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: bonusController,
                      decoration: const InputDecoration(
                          labelText: 'Bonus (PKR) / بونس'),
                      keyboardType: TextInputType.number,
                      validator: (value) =>
                          optionalAmountValidator(value, label: 'bonus'),
                    ),
                    TextFormField(
                      controller: absentController,
                      decoration: InputDecoration(
                        labelText: 'Absent days / غیر حاضری کے دن'
                            '${suggestedAbsent > 0 ? ' (attendance: $suggestedAbsent)' : ''}',
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDialogState(() {}),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Deduct for absence / غیر حاضری کی کٹوتی '
                        '(${formatPkr(suggested)} = basic/30 × $absentDays)',
                        style: const TextStyle(fontSize: 13),
                      ),
                      value: applyAbsent,
                      onChanged: (value) =>
                          setDialogState(() => applyAbsent = value ?? false),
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
    await _runAction(
      () async {
        await _payroll.adjustPayslip(
          payslip: payslip,
          bonus: parseAmount(bonusController.text) ?? 0,
          absentDays: int.tryParse(absentController.text.trim()) ?? 0,
          applyAbsent: applyAbsent,
        );
      },
      successMessage: 'Payslip adjusted. / پے سلپ بدل گئی۔',
      actionLabel: 'adjust payslip',
    );
  }

  Future<void> _addAdvance() async {
    if (_teachers.isEmpty) {
      showErrorSnackBar(context, 'No teachers found.');
      return;
    }
    final formKey = GlobalKey<FormState>();
    var teacherId = _teachers.first.id;
    final amountController = TextEditingController();
    final dateController =
        TextEditingController(text: dateOnlyText(DateTime.now()));
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add Salary Advance / پیشگی شامل کریں'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: teacherId,
                    decoration:
                        const InputDecoration(labelText: 'Teacher / استاد'),
                    items: [
                      for (final teacher in _teachers)
                        DropdownMenuItem(
                          value: teacher.id,
                          child: Text(teacher.name),
                        ),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => teacherId = value ?? teacherId),
                  ),
                  TextFormField(
                    controller: amountController,
                    decoration:
                        const InputDecoration(labelText: 'Amount (PKR) / رقم'),
                    keyboardType: TextInputType.number,
                    validator: (value) => positiveAmountValidator(value),
                  ),
                  TextFormField(
                    controller: dateController,
                    decoration: const InputDecoration(
                        labelText: 'Date (yyyy-MM-dd) / تاریخ'),
                    validator: (value) =>
                        DateTime.tryParse(value?.trim() ?? '') == null
                            ? 'Please enter date as yyyy-MM-dd'
                            : null,
                  ),
                  TextFormField(
                    controller: reasonController,
                    decoration: const InputDecoration(
                        labelText: 'Reason / وجہ (optional)'),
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
              child: const Text('Add / شامل کریں'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runAction(
      () => _payroll.addAdvance(
        teacherId: teacherId,
        amount: parseAmount(amountController.text) ?? 0,
        date: DateTime.parse(dateController.text.trim()),
        reason: reasonController.text,
      ),
      successMessage: 'Advance recorded. / پیشگی درج ہو گئی۔',
      actionLabel: 'add advance',
    );
  }

  // -- Runs tab ---------------------------------------------------------------

  Widget _buildRunsTab(bool canManage) {
    final run = _selectedRun;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!canManage) ...[
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Read-only: payroll is managed by admin/principal. '
                  '/ صرف دیکھ سکتے ہیں۔',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: canManage && !_busy ? _generateRun : null,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Generate Month / مہینہ بنائیں'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.pushNamed(RouteNames.salaryProfiles),
                  icon: const Icon(Icons.badge_rounded),
                  label: const Text('Salary Profiles'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_runs.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No payroll runs yet. / ابھی کوئی تنخواہ نہیں بنی۔\n'
                  'Set salary profiles, then generate a month.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            for (final candidate in _runs)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                color: run?.id == candidate.id ? Colors.teal.shade50 : null,
                child: ListTile(
                  leading: const Icon(Icons.payments_rounded),
                  title: Text(
                    candidate.month,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${candidate.status.label} • '
                    '${formatPkr(candidate.totalAmount)}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _load(keepRunId: candidate.id),
                ),
              ),
          if (run != null) ...[
            const Divider(height: 32),
            Text(
              '${run.month} — ${run.status.label}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              'Total net: ${formatPkr(run.totalAmount)} • '
              '${_payslips.length} payslips'
              '${run.isDraft ? ' • advance recovery shown is planned; it is applied on finalize' : ''}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            if (canManage)
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (run.isDraft) ...[
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _confirmAndRun(
                                title: 'Regenerate Draft?',
                                message:
                                    'Payslips will be rebuilt from current '
                                    'salary profiles. Bonus/absent '
                                    'adjustments on this draft will be lost.',
                                action: () => _payroll.regenerateDraftRun(run),
                                successMessage:
                                    'Draft regenerated. / مسودہ دوبارہ بن گیا۔',
                                actionLabel: 'regenerate draft',
                              ),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Regenerate Draft'),
                    ),
                    ElevatedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _confirmAndRun(
                                title: 'Finalize Payroll? / حتمی کریں؟',
                                message: 'The run will lock. Advance recovery '
                                    'is applied oldest-first and advances '
                                    'are updated. Payslips can then be '
                                    'marked paid.',
                                action: () => _payroll.finalizeRun(run),
                                successMessage:
                                    'Payroll finalized. / تنخواہ حتمی ہو گئی۔',
                                actionLabel: 'finalize payroll',
                              ),
                      icon: const Icon(Icons.lock_rounded),
                      label: const Text('Finalize / حتمی کریں'),
                    ),
                  ],
                  if (run.status == PayrollRunStatus.finalized)
                    ElevatedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _confirmAndRun(
                                title: 'Mark All Paid?',
                                message: 'All pending payslips in ${run.month} '
                                    'will be marked paid.',
                                action: () => _payroll.markRunPaid(run),
                                successMessage:
                                    'Payroll marked paid. / ادائیگی درج ہو گئی۔',
                                actionLabel: 'mark payroll paid',
                              ),
                      icon: const Icon(Icons.done_all_rounded),
                      label: const Text('Mark All Paid'),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            for (final payslip in _payslips)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(
                    payslip.isPaid
                        ? Icons.check_circle_rounded
                        : Icons.pending_actions_rounded,
                    color: payslip.isPaid ? Colors.green : Colors.orange,
                  ),
                  title: Text(
                    '${payslip.teacherName} — '
                    '${formatPkr(payslip.netAmount)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text([
                    'Basic ${formatPkr(payslip.basic)}',
                    if (payslip.allowancesTotal > 0)
                      '+${formatPkr(payslip.allowancesTotal)} allowances',
                    if (payslip.bonus > 0) '+${formatPkr(payslip.bonus)} bonus',
                    if (payslip.deductionsTotal > 0)
                      '-${formatPkr(payslip.deductionsTotal)} deductions',
                    if (payslip.absentDeduction > 0)
                      '-${formatPkr(payslip.absentDeduction)} absent (${payslip.absentDays}d)',
                    if (payslip.advanceRecovery > 0)
                      '-${formatPkr(payslip.advanceRecovery)} advance recovery',
                    payslip.isPaid ? 'PAID' : 'Pending',
                  ].join(' • ')),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (canManage && run.isDraft)
                        IconButton(
                          icon: const Icon(Icons.tune_rounded),
                          tooltip: 'Adjust (bonus / absent)',
                          onPressed:
                              _busy ? null : () => _adjustPayslip(payslip),
                        ),
                      if (canManage &&
                          run.status == PayrollRunStatus.finalized &&
                          !payslip.isPaid)
                        IconButton(
                          icon: const Icon(Icons.payments_rounded,
                              color: Colors.green),
                          tooltip: 'Mark paid',
                          onPressed: _busy
                              ? null
                              : () => _runAction(
                                    () => _payroll.markPayslipPaid(payslip),
                                    successMessage:
                                        'Payslip marked paid. / ادا شدہ درج ہو گیا۔',
                                    actionLabel: 'mark payslip paid',
                                  ),
                        ),
                      PrintShareMenu(
                        tooltip: 'Payslip PDF',
                        onPrint: () =>
                            printPayslip(context, payslip, run.month),
                        onShare: () =>
                            sharePayslip(context, payslip, run.month),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  // -- Advances tab -------------------------------------------------------------

  Widget _buildAdvancesTab(bool canManage) {
    final outstandingTotal = outstandingAdvances(_advances);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Outstanding advances: ${formatPkr(outstandingTotal)}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 4),
          const Text(
            'Recovered oldest-first from payslips when a payroll run '
            'is finalized.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          if (canManage)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _busy ? null : _addAdvance,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Advance / پیشگی شامل کریں'),
              ),
            ),
          const SizedBox(height: 16),
          if (_advances.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No advances yet. / ابھی کوئی پیشگی نہیں۔'),
              ),
            )
          else
            for (final advance in _advances)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(
                    Icons.handshake_rounded,
                    color: advance.outstanding > 0
                        ? Colors.orange.shade800
                        : Colors.green,
                  ),
                  title: Text(
                    '${advance.teacherName} — ${formatPkr(advance.amount)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text([
                    dateOnlyText(advance.date),
                    advance.status.label,
                    'recovered ${formatPkr(advance.recoveredAmount)}',
                    'outstanding ${formatPkr(advance.outstanding)}',
                    if (advance.reason.isNotEmpty) advance.reason,
                  ].join(' • ')),
                ),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canManage = canManagePayroll(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Payroll / تنخواہیں'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh',
              onPressed: () => _load(),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Monthly Payroll'),
              Tab(text: 'Advances / پیشگی'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _setupMissing
                ? Phase6bSetupState(onRetry: () => _load())
                : _error != null
                    ? AppErrorWidget(message: _error!, onRetry: () => _load())
                    : TabBarView(
                        children: [
                          _buildRunsTab(canManage),
                          _buildAdvancesTab(canManage),
                        ],
                      ),
      ),
    );
  }
}
