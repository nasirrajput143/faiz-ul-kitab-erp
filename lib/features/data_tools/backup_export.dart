import 'dart:convert';

import 'package:faiz_ul_kitab/core/export/csv_export.dart';

/// Backup / export-all bundle building (Phase 7, workstream D1).
///
/// Pure Dart: the service fetches rows table by table, this file turns
/// them into one JSON bundle (manifest + all tables) and per-table CSVs.
/// There is no zip package in the app, so the UI shares the JSON bundle
/// as the single complete backup file, and can additionally share the
/// CSVs as multiple files in one share sheet (share_plus supports a
/// file list). See docs/BACKUP_RESTORE.md for restore guidance.

/// Tables included in a full backup, in dependency-friendly order
/// (structure first, then people, then activity/finance). Names match
/// supabase/schema_snapshot.sql + phase6a/6b/6c SQL. `profiles` is
/// deliberately excluded: it mirrors auth users and contains emails;
/// login accounts are recreated through the app, not restored from a
/// file. A table that is missing or not readable for the signed-in
/// role is skipped and recorded in the manifest, never fatal.
const List<String> backupTableNames = [
  'academic_years',
  'classes',
  'sections',
  'subjects',
  'subject_assignments',
  'students',
  'teachers',
  'attendance_records',
  'student_diaries',
  'hifz_records',
  'exams',
  'exam_subjects',
  'exam_results',
  'exam_marks',
  'fee_structures',
  'student_concessions',
  'fee_vouchers',
  'fee_payments',
  'financial_transactions',
  'funds',
  'donations',
  'salary_profiles',
  'payroll_runs',
  'payslips',
  'salary_advances',
  'notices',
  'timetable_entries',
  'parent_links',
  'institution_settings',
];

/// Fetch outcome for one table: either its rows, or why it was skipped.
class BackupTableResult {
  final String table;
  final List<Map<String, dynamic>> rows;

  /// Non-null when the table could not be read (missing table, RLS
  /// denial, network…). The bundle records this in the manifest.
  final String? skippedReason;

  const BackupTableResult({
    required this.table,
    required this.rows,
    this.skippedReason,
  });

  bool get isSkipped => skippedReason != null;
  int get rowCount => rows.length;
}

/// Builds the backup bundle map:
///
/// ```json
/// {
///   "manifest": {
///     "app": "Faiz-ul-Kitab", "appVersion": "1.1.0",
///     "exportedAt": "<iso8601>", "formatVersion": 1,
///     "tables": {"students": {"rows": 120}, ...},
///     "skippedTables": {"exam_marks": "<reason>"},
///     "totalRows": 1234
///   },
///   "data": {"students": [ {...}, ... ], ...}
/// }
/// ```
Map<String, dynamic> buildBackupBundle({
  required List<BackupTableResult> tables,
  required DateTime exportedAt,
  required String appVersion,
}) {
  final tableManifest = <String, dynamic>{};
  final skipped = <String, dynamic>{};
  final data = <String, dynamic>{};
  var totalRows = 0;
  for (final result in tables) {
    if (result.isSkipped) {
      skipped[result.table] = result.skippedReason;
      tableManifest[result.table] = {'rows': 0, 'skipped': true};
    } else {
      tableManifest[result.table] = {'rows': result.rowCount};
      data[result.table] = result.rows;
      totalRows += result.rowCount;
    }
  }
  return {
    'manifest': {
      'app': 'Faiz-ul-Kitab',
      'appVersion': appVersion,
      'formatVersion': 1,
      'exportedAt': exportedAt.toIso8601String(),
      'totalRows': totalRows,
      'tables': tableManifest,
      'skippedTables': skipped,
      'note': 'Contains personal data (students, teachers, fees). '
          'Keep this file safe and private. Restore is manual via the '
          'Supabase dashboard/SQL — see docs/BACKUP_RESTORE.md.',
    },
    'data': data,
  };
}

/// Pretty-printed JSON for the bundle file.
String backupBundleToJson(Map<String, dynamic> bundle) =>
    const JsonEncoder.withIndent('  ').convert(bundle);

String _stamp(DateTime d) => '${d.year.toString().padLeft(4, '0')}'
    '${d.month.toString().padLeft(2, '0')}'
    '${d.day.toString().padLeft(2, '0')}_'
    '${d.hour.toString().padLeft(2, '0')}'
    '${d.minute.toString().padLeft(2, '0')}';

/// `faizulkitab_backup_yyyyMMdd_HHmm.json`
String backupJsonFilename(DateTime exportedAt) =>
    'faizulkitab_backup_${_stamp(exportedAt)}.json';

/// `faizulkitab_<table>_yyyyMMdd_HHmm.csv`
String backupCsvFilename(String table, DateTime exportedAt) =>
    'faizulkitab_${table}_${_stamp(exportedAt)}.csv';

/// CSV for one table's rows. Columns are the union of all row keys in
/// first-seen order (rows from PostgREST normally share keys, but a
/// null-heavy row must not drop a column). Nested values (maps/lists)
/// are JSON-encoded into the cell. Empty table → empty string (the UI
/// skips sharing it).
String backupTableToCsv(List<Map<String, dynamic>> rows) {
  if (rows.isEmpty) return '';
  final columns = <String>[];
  final seen = <String>{};
  for (final row in rows) {
    for (final key in row.keys) {
      if (seen.add(key)) columns.add(key);
    }
  }
  Object? cell(Object? value) {
    if (value == null) return '';
    if (value is Map || value is List) return jsonEncode(value);
    return value;
  }

  return buildCsv(columns, [
    for (final row in rows) [for (final c in columns) cell(row[c])],
  ]);
}
