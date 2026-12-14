import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import 'package:faiz_ul_kitab/core/config/app_config.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/data_tools/backup_export.dart';
import 'package:faiz_ul_kitab/features/data_tools/data_tools_service.dart';

/// Backup / export-all (Phase 7, workstream D1). Admin only.
///
/// Coordinator integration: route `/settings/backup`, gate to admin
/// (the page also checks the role itself when an [AuthBloc] is in
/// scope). Drawer/settings label: "Backup & Export / بیک اپ و برآمد".
///
/// No zip package exists in the app, so the complete backup is one
/// JSON bundle file (manifest + every table). Per-table CSVs can be
/// shared together as multiple files in one share sheet, or one by
/// one. Restore is manual by design — see docs/BACKUP_RESTORE.md.
class BackupExportPage extends StatefulWidget {
  /// Optional service override for tests.
  final DataToolsService? service;

  const BackupExportPage({super.key, this.service});

  @override
  State<BackupExportPage> createState() => _BackupExportPageState();
}

class _BackupExportPageState extends State<BackupExportPage> {
  late final DataToolsService _service = widget.service ?? DataToolsService();

  bool _busy = false;
  String? _progressLabel;
  List<BackupTableResult>? _results;
  DateTime? _exportedAt;

  UserRole? get _role {
    try {
      final state = context.read<AuthBloc>().state;
      return state is AuthenticatedState ? state.user.role : null;
    } catch (_) {
      return null; // No AuthBloc in scope: route gate decides.
    }
  }

  bool get _isAdmin {
    final role = _role;
    return role == null || role == UserRole.admin;
  }

  Future<void> _runBackup() async {
    setState(() {
      _busy = true;
      _results = null;
      _progressLabel = null;
    });
    try {
      final results = await _service.fetchBackupTables(
        onProgress: (table, index, total) {
          if (mounted) {
            setState(() => _progressLabel = '${index + 1}/$total — $table');
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _results = results;
        _exportedAt = DateTime.now();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'create the backup')),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progressLabel = null;
        });
      }
    }
  }

  XFile _csvFile(BackupTableResult result, DateTime exportedAt) {
    final filename = backupCsvFilename(result.table, exportedAt);
    final bytes = Uint8List.fromList([
      0xEF, 0xBB, 0xBF, // UTF-8 BOM so Excel renders Urdu correctly.
      ...utf8.encode(backupTableToCsv(result.rows)),
    ]);
    return XFile.fromData(bytes, name: filename, mimeType: 'text/csv');
  }

  Future<void> _shareJson() async {
    final results = _results;
    final exportedAt = _exportedAt;
    if (results == null || exportedAt == null) return;
    try {
      final bundle = buildBackupBundle(
        tables: results,
        exportedAt: exportedAt,
        appVersion: AppConfig.appVersion,
      );
      final filename = backupJsonFilename(exportedAt);
      final bytes = Uint8List.fromList(utf8.encode(backupBundleToJson(bundle)));
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, name: filename, mimeType: 'application/json'),
          ],
          fileNameOverrides: [filename],
          subject: filename,
        ),
      );
    } catch (e) {
      _showShareError(e);
    }
  }

  Future<void> _shareAllCsvs() async {
    final results = _results;
    final exportedAt = _exportedAt;
    if (results == null || exportedAt == null) return;
    final nonEmpty =
        results.where((r) => !r.isSkipped && r.rowCount > 0).toList();
    if (nonEmpty.isEmpty) return;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [for (final r in nonEmpty) _csvFile(r, exportedAt)],
          fileNameOverrides: [
            for (final r in nonEmpty) backupCsvFilename(r.table, exportedAt),
          ],
          subject: 'Faiz-ul-Kitab backup CSVs',
        ),
      );
    } catch (e) {
      _showShareError(e);
    }
  }

  Future<void> _shareOneCsv(BackupTableResult result) async {
    final exportedAt = _exportedAt;
    if (exportedAt == null) return;
    try {
      final filename = backupCsvFilename(result.table, exportedAt);
      await SharePlus.instance.share(
        ShareParams(
          files: [_csvFile(result, exportedAt)],
          fileNameOverrides: [filename],
          subject: filename,
        ),
      );
    } catch (e) {
      _showShareError(e);
    }
  }

  void _showShareError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(friendlyErrorMessage(e, action: 'share the backup')),
      backgroundColor: Colors.red,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Export / بیک اپ و برآمد')),
      body: !_isAdmin
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'بیک اپ صرف منتظم (Admin) بنا سکتا ہے۔\n'
                  'Only the Admin can create a backup.',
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
                      '⚠️ بیک اپ فائل میں طلباء، اساتذہ اور فیس کا ذاتی ڈیٹا '
                      'ہوتا ہے۔ اسے محفوظ اور خفیہ جگہ رکھیں، ہر کسی کو نہ '
                      'بھیجیں۔\n'
                      'The backup file contains personal data '
                      '(students, teachers, fees). Keep it somewhere '
                      'safe and private; do not forward it to everyone.',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'مکمل بیک اپ ایک JSON فائل میں بنتا ہے جس میں تمام '
                  'ٹیبلز شامل ہوتے ہیں۔ ہر ٹیبل کی الگ CSV بھی مل سکتی '
                  'ہے۔ بحالی (Restore) خودکار نہیں ہے — ضرورت پڑنے پر '
                  'منتظم Supabase ڈیش بورڈ سے دستی طور پر بحال کرتا ہے '
                  '(تفصیل: docs/BACKUP_RESTORE.md)۔\n'
                  'The full backup is one JSON file containing every '
                  'table. A separate CSV per table is also available. '
                  'There is no automatic restore by design — if ever '
                  'needed, the admin restores manually via the '
                  'Supabase dashboard (see docs/BACKUP_RESTORE.md).',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.grey.shade700),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _busy ? null : _runBackup,
                  icon: const Icon(Icons.backup_rounded),
                  label: const Text('Create Backup / بیک اپ بنائیں'),
                ),
                if (_busy) ...[
                  const SizedBox(height: 24),
                  const Center(child: CircularProgressIndicator()),
                  if (_progressLabel != null) ...[
                    const SizedBox(height: 8),
                    Center(child: Text(_progressLabel!)),
                  ],
                ],
                if (_results != null) ..._buildResults(context, theme),
              ],
            ),
    );
  }

  List<Widget> _buildResults(BuildContext context, ThemeData theme) {
    final results = _results!;
    final exportedAt = _exportedAt!;
    final totalRows = results.fold<int>(0, (sum, r) => sum + r.rowCount);
    final skipped = results.where((r) => r.isSkipped).toList();
    return [
      const SizedBox(height: 16),
      const Divider(),
      Text(
        'Backup Ready / بیک اپ تیار ہے',
        style:
            theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 4),
      Text(
        '${backupJsonFilename(exportedAt)} • $totalRows rows / قطاریں'
        '${skipped.isEmpty ? '' : ' • ${skipped.length} tables skipped / ٹیبلز رہ گئے'}',
        style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
      ),
      const SizedBox(height: 12),
      ElevatedButton.icon(
        onPressed: _shareJson,
        icon: const Icon(Icons.share_rounded),
        label: const Text('Share Full Backup (JSON) / مکمل بیک اپ بھیجیں'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _shareAllCsvs,
        icon: const Icon(Icons.table_view_rounded),
        label: const Text('Share All CSVs / تمام CSV فائلیں بھیجیں'),
      ),
      const SizedBox(height: 16),
      Text(
        'Tables / ٹیبلز',
        style:
            theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      for (final result in results)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Icon(
              result.isSkipped
                  ? Icons.warning_amber_rounded
                  : Icons.table_chart_rounded,
              color: result.isSkipped ? Colors.amber.shade800 : null,
            ),
            title: Text(result.table),
            subtitle: Text(
              result.isSkipped
                  ? 'رہ گیا / Skipped: ${result.skippedReason}'
                  : '${result.rowCount} rows / قطاریں',
            ),
            trailing: (!result.isSkipped && result.rowCount > 0)
                ? IconButton(
                    icon: const Icon(Icons.share_rounded),
                    tooltip: 'Share CSV / CSV بھیجیں',
                    onPressed: () => _shareOneCsv(result),
                  )
                : null,
          ),
        ),
      const SizedBox(height: 24),
    ];
  }
}
