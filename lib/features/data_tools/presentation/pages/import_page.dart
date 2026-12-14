import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/export/csv_export.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/data_tools/csv_import.dart';
import 'package:faiz_ul_kitab/features/data_tools/data_tools_service.dart';

/// CSV import for students & teachers (Phase 7, workstream B).
///
/// Coordinator integration: route `/settings/import`, gate to
/// admin + principal (the page also checks the role itself when an
/// [AuthBloc] is in scope). Drawer/settings label:
/// "Import Data / ڈیٹا درآمد کریں".
///
/// CSV only: the `excel` package conflicts with the `xml` version the
/// `pdf` package needs, so .xlsx must be saved as CSV from Excel first
/// (File → Save As → CSV UTF-8). The page states this up front.
class DataImportPage extends StatefulWidget {
  /// Optional service override for tests.
  final DataToolsService? service;

  const DataImportPage({super.key, this.service});

  @override
  State<DataImportPage> createState() => _DataImportPageState();
}

class _DataImportPageState extends State<DataImportPage> {
  late final DataToolsService _service = widget.service ?? DataToolsService();

  ImportKind _kind = ImportKind.students;
  bool _createMissingClasses = true;
  bool _busy = false;
  String? _fileName;
  List<List<String>>? _parsed;
  Set<String> _existingKeys = const {};
  Set<String> _knownClassNames = const {};
  ImportPreview? _preview;

  UserRole? get _role {
    try {
      final state = context.read<AuthBloc>().state;
      return state is AuthenticatedState ? state.user.role : null;
    } catch (_) {
      return null; // No AuthBloc in scope: route gate decides.
    }
  }

  bool get _canImport {
    final role = _role;
    return role == null || role == UserRole.admin || role == UserRole.principal;
  }

  void _rebuildPreview() {
    final parsed = _parsed;
    if (parsed == null) {
      _preview = null;
      return;
    }
    _preview = buildImportPreview(
      kind: _kind,
      parsed: parsed,
      existingKeys: _existingKeys,
      knownClassNames: _knownClassNames,
      createMissingClasses: _createMissingClasses,
    );
  }

  Future<void> _pickFile() async {
    setState(() => _busy = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv'],
      );
      if (files.isEmpty) return; // User cancelled.
      final file = files.first;
      final bytes = await file.readAsBytes();
      final parsed = parseCsv(decodeCsvBytes(bytes));

      // Duplicate checks need the current keys (and class names for
      // students). If this fetch fails the preview would lie about
      // duplicates, so surface the error instead of guessing.
      final existingKeys = await _service.fetchExistingKeys(_kind);
      var knownClasses = const <String>{};
      if (_kind == ImportKind.students) {
        final classes = await _service.fetchClasses();
        knownClasses = classes.map((c) => c.name).toSet();
      }
      if (!mounted) return;
      setState(() {
        _fileName = file.name;
        _parsed = parsed;
        _existingKeys = existingKeys;
        _knownClassNames = knownClasses;
        _rebuildPreview();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(friendlyErrorMessage(e, action: 'read the selected file')),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareTemplate() async {
    try {
      await shareCsv(
        _kind == ImportKind.students
            ? 'students_import_template.csv'
            : 'teachers_import_template.csv',
        importTemplateCsv(_kind),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'share the template')),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  Future<void> _runImport() async {
    final preview = _preview;
    if (preview == null || preview.validCount == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Import / درآمد کریں؟'),
        content: Text(
          '${preview.validCount} درست قطاریں درآمد کی جائیں گی۔\n'
          '${preview.errorCount} غلط قطاریں چھوڑ دی جائیں گی۔'
          '${preview.newClassNames.isEmpty ? '' : '\nنئی کلاسز بنیں گی: ${preview.newClassNames.join(', ')}'}\n\n'
          'Import ${preview.validCount} valid rows? '
          '${preview.errorCount} error rows will be skipped.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel / منسوخ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Import / درآمد کریں'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final result = await _service.importRows(
        kind: _kind,
        validRows: preview.validRows,
        createMissingClasses: _createMissingClasses,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Import Complete / درآمد مکمل'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '✅ ${result.importedCount} ریکارڈ درآمد ہو گئے۔\n'
                  '${result.importedCount} records imported.',
                ),
                if (result.createdClassNames.isNotEmpty)
                  Text(
                    '\nنئی کلاسز: ${result.createdClassNames.join(', ')}\n'
                    'New classes created: '
                    '${result.createdClassNames.join(', ')}',
                  ),
                if (preview.errorCount > 0)
                  Text(
                    '\n⚠️ ${preview.errorCount} غلط قطاریں درآمد نہیں ہوئیں '
                    '(اوپر فہرست دیکھیں)۔\n'
                    '${preview.errorCount} error rows were not imported '
                    '(see the list above).',
                  ),
                if (result.skipped.isNotEmpty) ...[
                  Text(
                    '\n⚠️ درآمد کے دوران ${result.skipped.length} قطاریں '
                    'رہ گئیں:\n${result.skipped.length} rows were skipped '
                    'during import:',
                  ),
                  for (final s in result.skipped)
                    Text(
                      '• Row ${s.rowNumber} (${s.keyValue}): '
                      '${s.reasonUrdu} / ${s.reasonEnglish}',
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK / ٹھیک ہے'),
            ),
          ],
        ),
      );
      // Refresh duplicate data so re-importing the same file now shows
      // every row as already existing instead of importing twice.
      final existingKeys = await _service.fetchExistingKeys(_kind);
      var knownClasses = _knownClassNames;
      if (_kind == ImportKind.students) {
        final classes = await _service.fetchClasses();
        knownClasses = classes.map((c) => c.name).toSet();
      }
      if (!mounted) return;
      setState(() {
        _existingKeys = existingKeys;
        _knownClassNames = knownClasses;
        _rebuildPreview();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'import the data')),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Import Data / ڈیٹا درآمد کریں')),
      body: !_canImport
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'آپ کو ڈیٹا درآمد کرنے کی اجازت نہیں ہے۔\n'
                  'Only Admin and Principal can import data.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: Colors.amber.shade50,
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'صرف CSV فائل درآمد ہو سکتی ہے۔ Excel فائل (.xlsx) کو '
                      'پہلے Excel میں کھول کر CSV (UTF-8) کے طور پر محفوظ کریں۔\n'
                      'Only CSV files can be imported. Save an Excel '
                      '(.xlsx) file as CSV UTF-8 first '
                      '(File → Save As → CSV UTF-8).',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SegmentedButton<ImportKind>(
                  segments: const [
                    ButtonSegment(
                      value: ImportKind.students,
                      icon: Icon(Icons.school_rounded),
                      label: Text('Students / طلباء'),
                    ),
                    ButtonSegment(
                      value: ImportKind.teachers,
                      icon: Icon(Icons.person_rounded),
                      label: Text('Teachers / اساتذہ'),
                    ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: _busy
                      ? null
                      : (selection) => setState(() {
                            _kind = selection.first;
                            _parsed = null;
                            _fileName = null;
                            _preview = null;
                          }),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _shareTemplate,
                        icon: const Icon(Icons.description_rounded),
                        label: const Text('Template CSV / نمونہ فائل'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _busy ? null : _pickFile,
                        icon: const Icon(Icons.upload_file_rounded),
                        label: const Text('Choose CSV / فائل منتخب کریں'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _kind == ImportKind.students
                      ? 'ضروری کالم: roll_number, full_name, father_name, '
                          'class۔ اردو ہیڈر بھی چلتے ہیں (نام، رول نمبر، '
                          'کلاس…)۔\nRequired columns: roll_number, '
                          'full_name, father_name, class. Urdu headers '
                          'also work.'
                      : 'ضروری کالم: employee_id, name۔ اردو ہیڈر بھی '
                          'چلتے ہیں (نام، ملازم نمبر…)۔\nRequired '
                          'columns: employee_id, name. Urdu headers also '
                          'work.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.grey.shade700),
                ),
                if (_kind == ImportKind.students) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                        'Create missing classes / نئی کلاسز خود بنائیں'),
                    subtitle: const Text(
                      'آن ہونے پر فائل میں موجود نئی کلاسز خود بن جائیں گی۔ '
                      'آف ہونے پر نامعلوم کلاس والی قطار غلط شمار ہوگی۔\n'
                      'On: classes named in the file are created '
                      'automatically. Off: rows with an unknown class '
                      'are errors.',
                    ),
                    value: _createMissingClasses,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() {
                              _createMissingClasses = value;
                              _rebuildPreview();
                            }),
                  ),
                ],
                if (_busy) ...[
                  const SizedBox(height: 24),
                  const Center(child: CircularProgressIndicator()),
                ],
                if (_preview != null) ..._buildPreview(context, theme),
              ],
            ),
    );
  }

  List<Widget> _buildPreview(BuildContext context, ThemeData theme) {
    final preview = _preview!;
    final mapping = preview.mapping;
    return [
      const SizedBox(height: 16),
      const Divider(),
      Text(
        'Preview / جائزہ — ${_fileName ?? ''}',
        style:
            theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      if (!mapping.isUsable)
        Card(
          color: Colors.red.shade50,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'ضروری کالم غائب ہیں: '
              '${mapping.missingRequiredFields.join(', ')}\n'
              'Missing required columns: '
              '${mapping.missingRequiredFields.join(', ')}. '
              'Use the template CSV and try again.',
            ),
          ),
        )
      else ...[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(
              avatar: const Icon(Icons.check_circle_rounded,
                  size: 18, color: Colors.green),
              label: Text('Valid / درست: ${preview.validCount}'),
            ),
            Chip(
              avatar:
                  const Icon(Icons.error_rounded, size: 18, color: Colors.red),
              label: Text('Errors / غلط: ${preview.errorCount}'),
            ),
            if (preview.skippedEmptyRows > 0)
              Chip(
                label: Text('Empty rows skipped / خالی قطاریں: '
                    '${preview.skippedEmptyRows}'),
              ),
            if (preview.newClassNames.isNotEmpty)
              Chip(
                avatar: const Icon(Icons.add_rounded, size: 18),
                label: Text('New classes / نئی کلاسز: '
                    '${preview.newClassNames.join(', ')}'),
              ),
          ],
        ),
        if (mapping.unknownHeaders.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'یہ کالم نظر انداز کیے جائیں گے: '
            '${mapping.unknownHeaders.join(', ')}\n'
            'Ignored columns: ${mapping.unknownHeaders.join(', ')}',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: Colors.grey.shade700),
          ),
        ],
        const SizedBox(height: 12),
        for (final row in preview.rows) _buildRowTile(row),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _busy || preview.validCount == 0 ? null : _runImport,
          icon: const Icon(Icons.cloud_upload_rounded),
          label: Text(
            'Import ${preview.validCount} valid rows / '
            '${preview.validCount} درست قطاریں درآمد کریں',
          ),
        ),
        const SizedBox(height: 24),
      ],
    ];
  }

  Widget _buildRowTile(ImportRow row) {
    final name = _kind == ImportKind.students
        ? row.valueOf('full_name')
        : row.valueOf('name');
    final key = row.valueOf(_kind.keyField);
    final detail = _kind == ImportKind.students
        ? row.valueOf('class_name')
        : row.valueOf('department');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          row.isValid ? Icons.check_circle_rounded : Icons.error_rounded,
          color: row.isValid ? Colors.green : Colors.red,
        ),
        title: Text(
          'Row ${row.rowNumber}: ${name.isEmpty ? '(no name)' : name}'
          '${key.isEmpty ? '' : ' • $key'}'
          '${detail.isEmpty ? '' : ' • $detail'}',
        ),
        subtitle: (row.errors.isEmpty && row.warnings.isEmpty)
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final e in row.errors)
                    Text('❌ ${e.message}',
                        style: const TextStyle(color: Colors.red)),
                  for (final w in row.warnings)
                    Text('⚠️ ${w.message}',
                        style: TextStyle(color: Colors.amber.shade900)),
                ],
              ),
      ),
    );
  }
}
