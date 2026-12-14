import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/data_tools/backup_export.dart';
import 'package:faiz_ul_kitab/features/data_tools/csv_import.dart';

/// Supabase operations for CSV import + backup export (Phase 7).
///
/// All reads/writes go through [resolveSupabaseClient] like every other
/// datasource, so Row Level Security decides what the signed-in role
/// may actually do; the pages only gate the UI. Errors are rethrown for
/// the UI to render via [friendlyErrorMessage], except per-table backup
/// failures and per-row import failures, which are reported in-band so
/// one bad table/row never loses the rest.

/// Outcome of an import run, for the summary dialog.
class ImportRunResult {
  final int importedCount;

  /// Rows that passed preview validation but failed at insert time
  /// (e.g. a duplicate created between preview and import), each with
  /// its spreadsheet row number and a bilingual reason.
  final List<SkippedImportRow> skipped;

  /// Classes created during this import (students only).
  final List<String> createdClassNames;

  const ImportRunResult({
    required this.importedCount,
    required this.skipped,
    required this.createdClassNames,
  });
}

class SkippedImportRow {
  final int rowNumber;
  final String keyValue;
  final String reasonUrdu;
  final String reasonEnglish;
  const SkippedImportRow({
    required this.rowNumber,
    required this.keyValue,
    required this.reasonUrdu,
    required this.reasonEnglish,
  });
}

class DataToolsService {
  final SupabaseClientService? supabaseService;

  DataToolsService({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  static const int _insertBatchSize = 100;
  static const int _fetchPageSize = 1000;

  /// Existing roll numbers (students) or employee IDs (teachers), for
  /// duplicate detection in the preview. Paged so a large table is not
  /// truncated by PostgREST row limits.
  Future<Set<String>> fetchExistingKeys(ImportKind kind) async {
    final keys = <String>{};
    var from = 0;
    while (true) {
      final data = await _client
          .from(kind.tableName)
          .select(kind.keyField)
          .range(from, from + _fetchPageSize - 1);
      final rows = data as List;
      for (final row in rows) {
        final value = (row as Map)[kind.keyField]?.toString().trim() ?? '';
        if (value.isNotEmpty) keys.add(value);
      }
      if (rows.length < _fetchPageSize) break;
      from += _fetchPageSize;
    }
    return keys;
  }

  /// Existing classes as (id, name, levelOrder) records.
  Future<List<({String id, String name, int levelOrder})>>
      fetchClasses() async {
    final data = await _client
        .from('classes')
        .select('id, name, level_order')
        .order('level_order', ascending: true)
        .order('name', ascending: true);
    return [
      for (final row in data as List)
        (
          id: (row as Map)['id']?.toString() ?? '',
          name: row['name']?.toString() ?? '',
          levelOrder: (row['level_order'] as num?)?.toInt() ?? 0,
        ),
    ];
  }

  /// Imports [validRows] (already preview-validated). Students: class
  /// names are resolved to `classes.id`, creating missing classes first
  /// when [createMissingClasses] is on (level_order continues after the
  /// current maximum; academic_year_id stays null, matching a class
  /// created without a year in Structure). Inserts run in batches; a
  /// failed batch falls back to row-by-row so only the offending rows
  /// are skipped, with reasons.
  Future<ImportRunResult> importRows({
    required ImportKind kind,
    required List<ImportRow> validRows,
    required bool createMissingClasses,
  }) async {
    final createdClassNames = <String>[];
    final classIdByName = <String, String>{}; // normalized name → id

    if (kind == ImportKind.students) {
      final existing = await fetchClasses();
      var maxLevel = 0;
      for (final c in existing) {
        classIdByName[c.name.trim().toLowerCase()] = c.id;
        if (c.levelOrder > maxLevel) maxLevel = c.levelOrder;
      }
      if (createMissingClasses) {
        final wanted = <String, String>{}; // normalized → display name
        for (final row in validRows) {
          final name = row.valueOf('class_name');
          final normalized = name.trim().toLowerCase();
          if (name.isNotEmpty && !classIdByName.containsKey(normalized)) {
            wanted[normalized] = name;
          }
        }
        for (final entry in wanted.entries) {
          maxLevel++;
          final inserted = await _client
              .from('classes')
              .insert({
                'name': entry.value,
                'level_order': maxLevel,
                'academic_year_id': null,
              })
              .select('id')
              .single();
          classIdByName[entry.key] = inserted['id']?.toString() ?? '';
          createdClassNames.add(entry.value);
        }
      }
    }

    Map<String, dynamic> payloadFor(ImportRow row) {
      if (kind == ImportKind.teachers) return teacherImportPayload(row);
      final classId =
          classIdByName[row.valueOf('class_name').trim().toLowerCase()];
      return studentImportPayload(row, classId: classId);
    }

    var imported = 0;
    final skipped = <SkippedImportRow>[];

    Future<void> insertOne(ImportRow row) async {
      try {
        await _client.from(kind.tableName).insert(payloadFor(row));
        imported++;
      } catch (e) {
        final friendly = friendlyError(e, action: 'import this row');
        skipped.add(SkippedImportRow(
          rowNumber: row.rowNumber,
          keyValue: row.valueOf(kind.keyField),
          reasonUrdu: friendly.urduMessage,
          reasonEnglish: friendly.englishDetail,
        ));
      }
    }

    for (var start = 0; start < validRows.length; start += _insertBatchSize) {
      final batch = validRows.skip(start).take(_insertBatchSize).toList();
      try {
        await _client
            .from(kind.tableName)
            .insert([for (final row in batch) payloadFor(row)]);
        imported += batch.length;
      } catch (_) {
        // One bad row must not lose the whole batch: retry singly so
        // the summary can name exactly which rows were skipped.
        for (final row in batch) {
          await insertOne(row);
        }
      }
    }

    AuditLogger.log(AuditActions.dataImported, kind.tableName,
        summary:
            'CSV import (${kind.name}): $imported imported, ${skipped.length} skipped'
            '${createdClassNames.isEmpty ? '' : ', classes created: ${createdClassNames.join(', ')}'}');
    return ImportRunResult(
      importedCount: imported,
      skipped: skipped,
      createdClassNames: createdClassNames,
    );
  }

  /// Fetches every backup table. Each table is read in pages of
  /// [_fetchPageSize] via `.range()` so large tables are complete. A
  /// table that errors (not created yet, RLS denial, …) is returned as
  /// skipped with the friendly reason; the rest still export.
  ///
  /// [onProgress] is called before each table fetch (for the UI).
  Future<List<BackupTableResult>> fetchBackupTables({
    void Function(String table, int index, int total)? onProgress,
  }) async {
    final results = <BackupTableResult>[];
    for (var i = 0; i < backupTableNames.length; i++) {
      final table = backupTableNames[i];
      onProgress?.call(table, i, backupTableNames.length);
      try {
        final rows = <Map<String, dynamic>>[];
        var from = 0;
        while (true) {
          final data = await _client
              .from(table)
              .select()
              .range(from, from + _fetchPageSize - 1);
          final page = data as List;
          rows.addAll(page.map((r) => Map<String, dynamic>.from(r as Map)));
          if (page.length < _fetchPageSize) break;
          from += _fetchPageSize;
        }
        results.add(BackupTableResult(table: table, rows: rows));
      } catch (e) {
        results.add(BackupTableResult(
          table: table,
          rows: const [],
          skippedReason: friendlyErrorMessage(e, action: 'read $table'),
        ));
      }
    }
    return results;
  }
}
