import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_depth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/finance_math.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_depth_widgets.dart';
import 'package:faiz_ul_kitab/features/payroll_management/domain/payroll_math.dart'
    show displayMonthLabel;
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/structure_management/data/datasources/structure_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/structure_management/domain/entities/structure.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';

/// Phase 6b: fee structures per class, bulk monthly voucher
/// generation, and late-fine settings.
///
/// Before supabase/phase6b_finance.sql runs: the Structures and
/// Late Fine tabs show the Urdu setup state, while Bulk Generation
/// still works with a manual amount (no structures/concessions).
/// Before phase6a runs, classes fall back to grade text.
class FeeStructuresPage extends StatefulWidget {
  const FeeStructuresPage({super.key});

  @override
  State<FeeStructuresPage> createState() => _FeeStructuresPageState();
}

class _FeeStructuresPageState extends State<FeeStructuresPage> {
  final _depth = FinanceDepthRemoteDataSource();

  bool _loading = true;
  String? _error;
  bool _structuresSetupMissing = false;
  bool _lateFineSetupMissing = false;
  List<FeeStructure> _structures = const [];
  List<SchoolClass> _classes = const [];
  List<String> _gradeNames = const [];
  String _academicYear = '';
  LateFineSettings _lateFine = const LateFineSettings();

  // Bulk generation form.
  final _monthController =
      TextEditingController(text: displayMonthLabel(DateTime.now()));
  final _manualAmountController = TextEditingController();
  final _dueDateController = TextEditingController(
      text: dateOnlyText(DateTime.now().add(const Duration(days: 10))));
  String _bulkClassKey = 'all';
  BulkGenerationPreview? _preview;
  bool _previewing = false;
  bool _generating = false;

  // Late fine form.
  bool _lateFineEnabled = false;
  final _lateFineAmountController = TextEditingController();
  final _lateFineGraceController = TextEditingController();
  bool _savingLateFine = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _monthController.dispose();
    _manualAmountController.dispose();
    _dueDateController.dispose();
    _lateFineAmountController.dispose();
    _lateFineGraceController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Classes (Phase 6a) — optional; grade text is the fallback.
      try {
        final snapshot = await StructureRemoteDataSourceImpl().loadStructure();
        _classes = snapshot.classes;
        _academicYear = snapshot.currentYear?.name ?? '';
      } on Phase6SetupException {
        _classes = const [];
      }
      if (_academicYear.isEmpty) {
        try {
          final settings = await SettingsRemoteDataSourceImpl().getSettings();
          _academicYear = settings.academicYear;
        } catch (_) {
          _academicYear = '';
        }
      }
      final students = await StudentRemoteDataSourceImpl().getStudents();
      _gradeNames = distinctClassNamesFromGrades(
          students.map((s) => s.gradeOrDepartment));

      try {
        _structures = await _depth.getFeeStructures();
        _structuresSetupMissing = false;
      } on Phase6bSetupException {
        _structures = const [];
        _structuresSetupMissing = true;
      }

      try {
        _lateFine = await _depth.getLateFineSettings();
        _lateFineSetupMissing = false;
      } on Phase6bSetupException {
        _lateFine = const LateFineSettings();
        _lateFineSetupMissing = true;
      }
      _lateFineEnabled = _lateFine.enabled;
      _lateFineAmountController.text = amountText(_lateFine.amount);
      _lateFineGraceController.text =
          _lateFine.graceDays == 0 ? '' : '${_lateFine.graceDays}';
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  // -- Structures tab --------------------------------------------------------

  Future<void> _editStructure([FeeStructure? existing]) async {
    final canManage = canManageFinance(context);
    if (!canManage) return;
    final formKey = GlobalKey<FormState>();
    var classKey = existing?.classId != null
        ? 'class:${existing!.classId}'
        : (existing != null && existing.className.isNotEmpty
            ? 'grade:${existing.className}'
            : (_classes.isNotEmpty
                ? 'class:${_classes.first.id}'
                : (_gradeNames.isNotEmpty
                    ? 'grade:${_gradeNames.first}'
                    : 'grade:')));
    final customClassController = TextEditingController(
        text: existing?.classId == null ? (existing?.className ?? '') : '');
    final yearController =
        TextEditingController(text: existing?.academicYear ?? _academicYear);
    final monthlyController =
        TextEditingController(text: amountText(existing?.monthlyAmount ?? 0));
    double headAmount(String name) {
      for (final head in existing?.heads ?? const <AmountRow>[]) {
        if (head.name.toLowerCase() == name.toLowerCase()) return head.amount;
      }
      return 0;
    }

    final tuitionController =
        TextEditingController(text: amountText(headAmount('Tuition')));
    final admissionController =
        TextEditingController(text: amountText(headAmount('Admission')));
    final examController =
        TextEditingController(text: amountText(headAmount('Exam')));
    final otherController =
        TextEditingController(text: amountText(headAmount('Other')));

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(existing == null
              ? 'New Fee Structure / نئی فیس اسٹرکچر'
              : 'Edit Fee Structure / فیس اسٹرکچر بدلیں'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: classKey,
                    decoration:
                        const InputDecoration(labelText: 'Class / کلاس'),
                    items: [
                      for (final schoolClass in _classes)
                        DropdownMenuItem(
                          value: 'class:${schoolClass.id}',
                          child: Text(schoolClass.name),
                        ),
                      for (final grade in _gradeNames)
                        if (!_classes.any(
                            (c) => c.name.toLowerCase() == grade.toLowerCase()))
                          DropdownMenuItem(
                            value: 'grade:$grade',
                            child: Text(grade),
                          ),
                      const DropdownMenuItem(
                        value: 'grade:',
                        child: Text('Other (type below) / دیگر'),
                      ),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => classKey = value ?? classKey),
                  ),
                  if (classKey == 'grade:')
                    TextFormField(
                      controller: customClassController,
                      decoration: const InputDecoration(
                          labelText: 'Class name / کلاس کا نام'),
                      validator: (value) =>
                          requiredFieldValidator(value, label: 'Class name'),
                    ),
                  TextFormField(
                    controller: yearController,
                    decoration: const InputDecoration(
                        labelText: 'Academic year / تعلیمی سال'),
                  ),
                  TextFormField(
                    controller: monthlyController,
                    decoration: const InputDecoration(
                        labelText: 'Monthly amount (PKR) / ماہانہ فیس'),
                    keyboardType: TextInputType.number,
                    validator: (value) =>
                        optionalAmountValidator(value, label: 'monthly amount'),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Fee heads (optional — if filled, their sum is the '
                    'monthly amount) / فیس کی مدات',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  TextFormField(
                    controller: tuitionController,
                    decoration:
                        const InputDecoration(labelText: 'Tuition / ٹیوشن فیس'),
                    keyboardType: TextInputType.number,
                    validator: (value) =>
                        optionalAmountValidator(value, label: 'tuition'),
                  ),
                  TextFormField(
                    controller: admissionController,
                    decoration: const InputDecoration(
                        labelText: 'Admission / داخلہ فیس'),
                    keyboardType: TextInputType.number,
                    validator: (value) =>
                        optionalAmountValidator(value, label: 'admission'),
                  ),
                  TextFormField(
                    controller: examController,
                    decoration:
                        const InputDecoration(labelText: 'Exam / امتحان فیس'),
                    keyboardType: TextInputType.number,
                    validator: (value) =>
                        optionalAmountValidator(value, label: 'exam'),
                  ),
                  TextFormField(
                    controller: otherController,
                    decoration:
                        const InputDecoration(labelText: 'Other / دیگر'),
                    keyboardType: TextInputType.number,
                    validator: (value) =>
                        optionalAmountValidator(value, label: 'other'),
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
                final heads = <AmountRow>[
                  if ((parseAmount(tuitionController.text) ?? 0) > 0)
                    AmountRow(
                        name: 'Tuition',
                        amount: parseAmount(tuitionController.text)!),
                  if ((parseAmount(admissionController.text) ?? 0) > 0)
                    AmountRow(
                        name: 'Admission',
                        amount: parseAmount(admissionController.text)!),
                  if ((parseAmount(examController.text) ?? 0) > 0)
                    AmountRow(
                        name: 'Exam',
                        amount: parseAmount(examController.text)!),
                  if ((parseAmount(otherController.text) ?? 0) > 0)
                    AmountRow(
                        name: 'Other',
                        amount: parseAmount(otherController.text)!),
                ];
                final monthly = resolveMonthlyAmount(
                  monthlyAmount: parseAmount(monthlyController.text) ?? 0,
                  heads: heads,
                );
                if (monthly <= 0) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Monthly amount or fee heads are required. '
                          'ماہانہ فیس یا مدات درج کریں۔'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                Navigator.of(dialogContext).pop(true);
                _saveStructure(
                  existing: existing,
                  classKey: classKey,
                  customClassName: customClassController.text,
                  academicYear: yearController.text,
                  monthlyAmount: monthly,
                  heads: heads,
                );
              },
              child: const Text('Save / محفوظ کریں'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      // _saveStructure reloads on success.
    }
  }

  Future<void> _saveStructure({
    FeeStructure? existing,
    required String classKey,
    required String customClassName,
    required String academicYear,
    required double monthlyAmount,
    required List<AmountRow> heads,
  }) async {
    String? classId;
    var className = customClassName.trim();
    if (classKey.startsWith('class:')) {
      classId = classKey.substring('class:'.length);
      for (final schoolClass in _classes) {
        if (schoolClass.id == classId) className = schoolClass.name;
      }
    } else if (classKey.startsWith('grade:') &&
        classKey.length > 'grade:'.length) {
      className = classKey.substring('grade:'.length);
    }
    try {
      await _depth.saveFeeStructure(
        id: existing?.id,
        classId: classId,
        className: className,
        monthlyAmount: monthlyAmount,
        heads: heads,
        academicYear: academicYear,
      );
      if (!mounted) return;
      showSuccessSnackBar(
          context, 'Fee structure saved. / فیس اسٹرکچر محفوظ ہو گئی۔');
      await _load();
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, e, action: 'save the fee structure');
      }
    }
  }

  Widget _buildStructuresTab(bool canManage) {
    if (_structuresSetupMissing) {
      return Phase6bSetupState(onRetry: _load);
    }
    if (_structures.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.account_tree_rounded,
                  size: 56, color: Colors.grey),
              const SizedBox(height: 16),
              const Text(
                'No fee structures yet. / ابھی کوئی فیس اسٹرکچر نہیں۔\n'
                'Add one per class, then bulk-generate monthly vouchers.',
                textAlign: TextAlign.center,
              ),
              if (canManage) ...[
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => _editStructure(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Fee Structure'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _structures.length,
      itemBuilder: (itemContext, index) {
        final structure = _structures[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: Icon(
              Icons.school_rounded,
              color: structure.isActive ? Colors.teal : Colors.grey,
            ),
            title: Text(
              structure.className.isEmpty ? 'Class' : structure.className,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text([
              formatPkr(structure.monthlyAmount),
              if (structure.academicYear.isNotEmpty) structure.academicYear,
              if (structure.heads.isNotEmpty)
                structure.heads
                    .map((h) => '${h.name} ${formatPkr(h.amount)}')
                    .join(' + '),
              if (!structure.isActive) 'Inactive / غیر فعال',
            ].join(' • ')),
            trailing: canManage
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_rounded),
                        tooltip: 'Edit',
                        onPressed: () => _editStructure(structure),
                      ),
                      IconButton(
                        icon: Icon(structure.isActive
                            ? Icons.pause_circle_outline_rounded
                            : Icons.play_circle_outline_rounded),
                        tooltip: structure.isActive ? 'Deactivate' : 'Activate',
                        onPressed: () async {
                          try {
                            await _depth.setFeeStructureActive(
                                structure.id, !structure.isActive);
                            await _load();
                          } catch (e) {
                            if (mounted) {
                              showErrorSnackBar(context, e,
                                  action: 'update the fee structure');
                            }
                          }
                        },
                      ),
                    ],
                  )
                : null,
          ),
        );
      },
    );
  }

  // -- Bulk generation tab ---------------------------------------------------

  ({String? classId, String className}) _bulkSelection() {
    if (_bulkClassKey.startsWith('class:')) {
      final id = _bulkClassKey.substring('class:'.length);
      var name = '';
      for (final schoolClass in _classes) {
        if (schoolClass.id == id) name = schoolClass.name;
      }
      return (classId: id, className: name);
    }
    if (_bulkClassKey.startsWith('grade:')) {
      return (
        classId: null,
        className: _bulkClassKey.substring('grade:'.length)
      );
    }
    return (classId: null, className: '');
  }

  Future<void> _previewBulk() async {
    final month = _monthController.text.trim();
    if (month.isEmpty) {
      showErrorSnackBar(context, 'Month is required.');
      return;
    }
    setState(() {
      _previewing = true;
      _preview = null;
    });
    try {
      final selection = _bulkSelection();
      final preview = await _depth.previewBulkGeneration(
        month: month,
        classId: selection.classId,
        className: selection.className,
        manualFallbackAmount: parseAmount(_manualAmountController.text),
        academicYear: _academicYear,
      );
      if (mounted) setState(() => _preview = preview);
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, e, action: 'preview voucher generation');
      }
    }
    if (mounted) setState(() => _previewing = false);
  }

  Future<void> _generateBulk() async {
    final preview = _preview;
    if (preview == null || preview.plan.toCreate.isEmpty) return;
    final dueDate = DateTime.tryParse(_dueDateController.text.trim());
    if (dueDate == null) {
      showErrorSnackBar(context, 'Enter due date as yyyy-MM-dd.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Generate Vouchers? / واؤچرز بنائیں؟'),
        content: Text(
          '${preview.plan.toCreate.length} vouchers for '
          '${_monthController.text.trim()} '
          '(payable ${formatPkr(preview.plan.totalPayable)}). '
          '${preview.plan.skippedDuplicates.length} duplicates will be '
          'skipped.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Generate / بنائیں'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _generating = true);
    try {
      final created = await _depth.executeBulkGeneration(
        plan: preview.plan,
        month: _monthController.text.trim(),
        dueDate: dueDate,
      );
      if (!mounted) return;
      showSuccessSnackBar(
        context,
        '$created vouchers created, '
        '${preview.plan.skippedDuplicates.length} duplicates skipped, '
        '${preview.plan.skippedNoAmount.length} without amount skipped. '
        '/ واؤچرز بن گئے۔',
      );
      setState(() => _preview = null);
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, e, action: 'generate vouchers');
      }
    }
    if (mounted) setState(() => _generating = false);
  }

  Widget _buildBulkTab(bool canManage) {
    final preview = _preview;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_structuresSetupMissing) ...[
            const Phase6bSetupBanner(),
            const SizedBox(height: 12),
            const Text(
              'Manual generation still works below. / '
              'دستی رقم سے واؤچرز پھر بھی بن سکتے ہیں۔',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _monthController,
            decoration: const InputDecoration(
              labelText: 'Month / مہینہ (e.g. December 2026)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _bulkClassKey,
            decoration: const InputDecoration(
              labelText: 'Class / کلاس',
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('All classes / تمام کلاسز'),
              ),
              for (final schoolClass in _classes)
                DropdownMenuItem(
                  value: 'class:${schoolClass.id}',
                  child: Text(schoolClass.name),
                ),
              for (final grade in _gradeNames)
                if (!_classes
                    .any((c) => c.name.toLowerCase() == grade.toLowerCase()))
                  DropdownMenuItem(
                    value: 'grade:$grade',
                    child: Text(grade),
                  ),
            ],
            onChanged: (value) => setState(() {
              _bulkClassKey = value ?? 'all';
              _preview = null;
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _manualAmountController,
            decoration: const InputDecoration(
              labelText: 'Manual amount if no structure (PKR) / دستی رقم',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _dueDateController,
            decoration: const InputDecoration(
              labelText: 'Due date (yyyy-MM-dd) / آخری تاریخ',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: canManage && !_previewing ? _previewBulk : null,
                  icon: _previewing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.preview_rounded),
                  label: const Text('Preview / جائزہ'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: canManage &&
                          !_generating &&
                          (preview?.plan.toCreate.isNotEmpty ?? false)
                      ? _generateBulk
                      : null,
                  icon: const Icon(Icons.receipt_long_rounded),
                  label: const Text('Generate / واؤچرز بنائیں'),
                ),
              ),
            ],
          ),
          if (preview != null) ...[
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Preview / جائزہ — ${_monthController.text.trim()}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    Text('To create: ${preview.plan.toCreate.length} vouchers'),
                    Text(
                        'Duplicates skipped: ${preview.plan.skippedDuplicates.length}'),
                    Text(
                        'No amount skipped: ${preview.plan.skippedNoAmount.length}'),
                    Text(
                        'Total payable: ${formatPkr(preview.plan.totalPayable)}'),
                    if (preview.plan.totalDiscount > 0)
                      Text(
                          'Concessions applied: ${formatPkr(preview.plan.totalDiscount)}'),
                    if (preview.setupIncomplete) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Fee structures/concessions are not set up yet; '
                        'manual amount was used. Run '
                        'supabase/phase6b_finance.sql for structures '
                        'and concessions.',
                        style: TextStyle(fontSize: 12, color: Colors.orange),
                      ),
                    ],
                    if (preview.plan.toCreate.isNotEmpty) ...[
                      const Divider(height: 24),
                      for (final planned in preview.plan.toCreate.take(20))
                        Text(
                          '${planned.student.studentName} '
                          '(${planned.student.rollNumber}) — '
                          '${formatPkr(planned.payableAmount)}'
                          '${planned.discountAmount > 0 ? ' (discount ${formatPkr(planned.discountAmount)})' : ''}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      if (preview.plan.toCreate.length > 20)
                        Text(
                          '… and ${preview.plan.toCreate.length - 20} more',
                          style:
                              const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // -- Late fine tab ---------------------------------------------------------

  Future<void> _saveLateFine() async {
    final amount = parseAmount(_lateFineAmountController.text) ?? 0;
    final grace = int.tryParse(_lateFineGraceController.text.trim()) ?? 0;
    if (_lateFineEnabled && amount <= 0) {
      showErrorSnackBar(
          context, 'Enter a late-fine amount, or turn the fine off.');
      return;
    }
    setState(() => _savingLateFine = true);
    try {
      await _depth.updateLateFineSettings(LateFineSettings(
        enabled: _lateFineEnabled,
        amount: amount,
        graceDays: grace < 0 ? 0 : grace,
      ));
      if (!mounted) return;
      showSuccessSnackBar(
          context, 'Late-fine settings saved. / جرمانے کی ترتیب محفوظ ہو گئی۔');
      await _load();
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, e, action: 'save late-fine settings');
      }
    }
    if (mounted) setState(() => _savingLateFine = false);
  }

  Widget _buildLateFineTab(bool canManage) {
    if (_lateFineSetupMissing) {
      return Phase6bSetupState(onRetry: _load);
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Late fine / تاخیر جرمانہ',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          const Text(
            'Off by default. When on, overdue vouchers past the grace '
            'days show a suggested fine on the Dues screen; staff '
            'apply or waive it per voucher. Nothing is fined '
            'automatically.',
            style: TextStyle(color: Colors.grey),
          ),
          SwitchListTile(
            title: const Text('Enable late fine / جرمانہ فعال کریں'),
            value: _lateFineEnabled,
            onChanged: canManage
                ? (value) => setState(() => _lateFineEnabled = value)
                : null,
          ),
          TextField(
            controller: _lateFineAmountController,
            decoration: const InputDecoration(
              labelText: 'Fine amount (PKR) / جرمانے کی رقم',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            enabled: canManage,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _lateFineGraceController,
            decoration: const InputDecoration(
              labelText: 'Grace days / رعایت کے دن',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            enabled: canManage,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: canManage && !_savingLateFine ? _saveLateFine : null,
              icon: const Icon(Icons.save_rounded),
              label: const Text('Save Settings / محفوظ کریں'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canManage = canManageFinance(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Fee Structures / فیس اسٹرکچر'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh',
              onPressed: _load,
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Structures'),
              Tab(text: 'Bulk Generate'),
              Tab(text: 'Late Fine'),
            ],
          ),
        ),
        floatingActionButton: canManage && !_structuresSetupMissing
            ? FloatingActionButton.extended(
                onPressed: () => _editStructure(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Structure'),
              )
            : null,
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? AppErrorWidget(message: _error!, onRetry: _load)
                : TabBarView(
                    children: [
                      _buildStructuresTab(canManage),
                      _buildBulkTab(canManage),
                      _buildLateFineTab(canManage),
                    ],
                  ),
      ),
    );
  }
}
