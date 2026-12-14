import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';

/// Phase 7c/f setup detection: the `audit_logs` and `device_tokens`
/// tables only exist after supabase/phase7_parts/c_audit_push.sql
/// (assembled into the Phase 7 SQL file the administrator runs) has
/// been applied. Until then:
///   * audit inserts fail silently (see AuditLogger — by design);
///   * the audit viewer shows the Urdu setup message below instead of
///     an error;
///   * push token saving fails silently (push itself stays gated off
///     unless built with --dart-define=PUSH_ENABLED=true).
///
/// Same detection style as lib/core/errors/setup_errors.dart: a
/// missing-object code AND one of this phase's object names, so the
/// message always names the right SQL file.

const String phase7AuditSetupUrdu = 'آڈٹ لاگ ابھی ڈیٹا بیس میں موجود نہیں ہے۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    'Phase 7 کی SQL فائل (supabase/phase7_parts/c_audit_push.sql والا حصہ) '
    'چلائیں، پھر دوبارہ کوشش کریں۔ اس دوران باقی نظام معمول کے مطابق '
    'چلتا رہے گا۔';

const String phase7AuditSetupEnglish =
    'The audit log is not set up in the database yet. Please ask the '
    'administrator to run the Phase 7 SQL file (the '
    'supabase/phase7_parts/c_audit_push.sql part) in the Supabase SQL '
    'Editor, then try again. The rest of the app keeps working '
    'meanwhile.';

/// Thrown by the audit viewer datasource before the SQL has run.
/// [friendlyError] passes the Urdu/English wording through unchanged.
class Phase7AuditSetupException extends UserFacingException {
  const Phase7AuditSetupException({
    super.urduMessage = phase7AuditSetupUrdu,
    super.englishMessage = phase7AuditSetupEnglish,
  });
}

/// Table names created by c_audit_push.sql.
const List<String> phase7AuditObjectNames = [
  'audit_logs',
  'device_tokens',
];

/// True when [error] means an audit/push table does not exist yet
/// (the Phase 7 SQL has not run), as opposed to a real failure such
/// as an RLS denial (42501).
bool isPhase7AuditSetupMissing(Object? error) {
  if (error == null) return false;
  if (error is Phase7AuditSetupException) return true;
  String? code;
  final text = StringBuffer(error.toString());
  if (error is PostgrestException) {
    code = error.code;
    text
      ..write(' ${error.message}')
      ..write(' ${error.details ?? ''}')
      ..write(' ${error.hint ?? ''}');
  }
  final lower = text.toString().toLowerCase();
  final mentionsObject =
      phase7AuditObjectNames.any((name) => lower.contains(name));
  if (!mentionsObject) return false;
  if (code == '42P01' ||
      code == '42703' ||
      code == 'PGRST205' ||
      code == 'PGRST204') {
    return true;
  }
  return lower.contains('42p01') ||
      lower.contains('42703') ||
      lower.contains('pgrst205') ||
      lower.contains('pgrst204') ||
      lower.contains('does not exist') ||
      lower.contains('schema cache') ||
      lower.contains('could not find') ||
      (lower.contains('relation') && lower.contains('not found'));
}
