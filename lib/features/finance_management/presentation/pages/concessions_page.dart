import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_depth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_depth_widgets.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

/// Phase 6b: student concessions (sibling / scholarship / staff /
/// other, percent or fixed). Applied automatically at bulk voucher
/// generation; several active concessions stack, capped at the fee.
class ConcessionsPage extends StatefulWidget {
  const ConcessionsPage({super.key});

  @override
  State<ConcessionsPage> createState() => _ConcessionsPageState();
}

class _ConcessionsPageState extends State<ConcessionsPage> {
  final _depth = FinanceDepthRemoteDataSource();

  bool _loading = true;
  bool _setupMissing = false;
  String? _error;
  List<StudentConcession> _concessions = const [];
  List<StudentModel> _students = const [];
  String _search = '';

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
      _students = await StudentRemoteDataSourceImpl().getStudents();
      try {
        _concessions = await _depth.getConcessions();
        _setupMissing = false;
      } on Phase6bSetupException {
        _concessions = const [];
        _setupMissing = true;
      }
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addConcession() async {
    final activeStudents = _students.where((s) => s.isActive).toList();
    if (activeStudents.isEmpty) {
      showErrorSnackBar(context, 'No active students found.');
      return;
    }
    final formKey = GlobalKey<FormState>();
    var studentId = activeStudents.first.id;
    var type = ConcessionType.sibling;
    var mode = ConcessionMode.percent;
    final valueController = TextEditingController();
    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add Concession / رعایت شامل کریں'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: studentId,
                    decoration:
                        const InputDecoration(labelText: 'Student / طالب علم'),
                    items: [
                      for (final student in activeStudents)
                        DropdownMenuItem(
                          value: student.id,
                          child: Text(
                              '${student.fullName} (${student.rollNumber})'),
                        ),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => studentId = value ?? studentId),
                  ),
                  DropdownButtonFormField<ConcessionType>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Type / قسم'),
                    items: [
                      for (final t in ConcessionType.values)
                        DropdownMenuItem(value: t, child: Text(t.label)),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => type = value ?? type),
                  ),
                  DropdownButtonFormField<ConcessionMode>(
                    initialValue: mode,
                    decoration:
                        const InputDecoration(labelText: 'Mode / طریقہ'),
                    items: const [
                      DropdownMenuItem(
                        value: ConcessionMode.percent,
                        child: Text('Percent % / فیصد'),
                      ),
                      DropdownMenuItem(
                        value: ConcessionMode.fixed,
                        child: Text('Fixed PKR / مقررہ رقم'),
                      ),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => mode = value ?? mode),
                  ),
                  TextFormField(
                    controller: valueController,
                    decoration: InputDecoration(
                      labelText: mode == ConcessionMode.percent
                          ? 'Percent (0-100)'
                          : 'Amount (PKR)',
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      final base = positiveAmountValidator(value);
                      if (base != null) return base;
                      final parsed = parseAmount(value ?? '') ?? 0;
                      if (mode == ConcessionMode.percent && parsed > 100) {
                        return 'Percent cannot exceed 100';
                      }
                      return null;
                    },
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
    try {
      await _depth.addConcession(
        studentId: studentId,
        type: type,
        mode: mode,
        value: parseAmount(valueController.text) ?? 0,
        reason: reasonController.text,
      );
      if (!mounted) return;
      showSuccessSnackBar(context, 'Concession added. / رعایت شامل ہو گئی۔');
      await _load();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, action: 'add concession');
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = canManageFinance(context);
    final query = _search.trim().toLowerCase();
    final visible = query.isEmpty
        ? _concessions
        : _concessions
            .where((c) =>
                c.studentName.toLowerCase().contains(query) ||
                c.rollNumber.toLowerCase().contains(query) ||
                c.type.label.toLowerCase().contains(query))
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Concessions / رعایتیں'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: canManage && !_setupMissing
          ? FloatingActionButton.extended(
              onPressed: _addConcession,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Concession'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _setupMissing
              ? Phase6bSetupState(onRetry: _load)
              : _error != null
                  ? AppErrorWidget(message: _error!, onRetry: _load)
                  : Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                          child: TextField(
                            decoration: const InputDecoration(
                              hintText: 'Search student / تلاش کریں',
                              prefixIcon: Icon(Icons.search_rounded),
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (value) =>
                                setState(() => _search = value),
                          ),
                        ),
                        Expanded(
                          child: visible.isEmpty
                              ? const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Text(
                                      'No concessions yet. / ابھی کوئی رعایت نہیں۔\n'
                                      'Concessions apply automatically when '
                                      'monthly vouchers are bulk-generated.',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.all(16),
                                  itemCount: visible.length,
                                  itemBuilder: (itemContext, index) {
                                    final concession = visible[index];
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      child: ListTile(
                                        leading: Icon(
                                          Icons.percent_rounded,
                                          color: concession.isActive
                                              ? Colors.teal
                                              : Colors.grey,
                                        ),
                                        title: Text(
                                          '${concession.studentName} '
                                          '(${concession.rollNumber})',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold),
                                        ),
                                        subtitle: Text([
                                          concession.type.label,
                                          concession.valueLabel,
                                          if (concession.reason.isNotEmpty)
                                            concession.reason,
                                          if (!concession.isActive)
                                            'Inactive / غیر فعال',
                                        ].join(' • ')),
                                        trailing: canManage
                                            ? IconButton(
                                                icon: Icon(concession.isActive
                                                    ? Icons
                                                        .pause_circle_outline_rounded
                                                    : Icons
                                                        .play_circle_outline_rounded),
                                                tooltip: concession.isActive
                                                    ? 'Deactivate'
                                                    : 'Activate',
                                                onPressed: () async {
                                                  try {
                                                    await _depth
                                                        .setConcessionActive(
                                                      concession.id,
                                                      !concession.isActive,
                                                    );
                                                    await _load();
                                                  } catch (e) {
                                                    if (mounted) {
                                                      showErrorSnackBar(
                                                          this.context, e,
                                                          action:
                                                              'update concession');
                                                    }
                                                  }
                                                },
                                              )
                                            : null,
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
    );
  }
}
