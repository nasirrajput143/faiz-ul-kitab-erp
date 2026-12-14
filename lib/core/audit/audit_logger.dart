import 'dart:async';

import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';

/// Phase 7c audit log: who did what, when.
///
/// [AuditLogger.log] is fire-and-forget and NEVER throws. It is a no-op
/// when nobody is signed in, when Supabase is not initialized, and when
/// the `audit_logs` table does not exist yet (before
/// supabase/phase7_parts/c_audit_push.sql — assembled into the Phase 7
/// SQL file — has been run). A failed audit insert must never break the
/// real operation (fee collection, payroll, login, ...), so every error
/// is swallowed here on purpose.
///
/// The actor (id / email / role) is resolved from the signed-in Supabase
/// user plus a `public.profiles` lookup, cached per user id so repeated
/// actions in one session do not re-query. RLS only allows inserting a
/// row whose `actor_id = auth.uid()`, so an actor can never forge
/// another user's entry; only admin/principal can read the log (see
/// lib/features/audit_log).

/// Canonical audit action names. Use these constants everywhere instead
/// of string literals so the viewer filter dropdown stays in sync.
abstract final class AuditActions {
  static const String login = 'login';
  static const String settingsUpdated = 'settings_updated';
  static const String accountCreated = 'account_created';

  static const String studentCreated = 'student_created';
  static const String studentUpdated = 'student_updated';
  static const String studentDeleted = 'student_deleted';
  static const String teacherCreated = 'teacher_created';
  static const String teacherUpdated = 'teacher_updated';
  static const String teacherDeleted = 'teacher_deleted';
  static const String dataImported = 'data_imported';

  static const String feeCollected = 'fee_collected';
  static const String feePaymentReversed = 'fee_payment_reversed';
  static const String vouchersBulkGenerated = 'vouchers_bulk_generated';
  static const String donationCreated = 'donation_created';

  static const String payrollFinalized = 'payroll_finalized';
  static const String payrollPaid = 'payroll_paid';

  static const String examPublished = 'exam_published';
  static const String examUnpublished = 'exam_unpublished';

  static const String studentsPromoted = 'students_promoted';

  /// Every known action, in viewer-dropdown order.
  static const List<String> all = [
    login,
    settingsUpdated,
    accountCreated,
    studentCreated,
    studentUpdated,
    studentDeleted,
    teacherCreated,
    teacherUpdated,
    teacherDeleted,
    dataImported,
    feeCollected,
    feePaymentReversed,
    vouchersBulkGenerated,
    donationCreated,
    payrollFinalized,
    payrollPaid,
    examPublished,
    examUnpublished,
    studentsPromoted,
  ];

  /// Urdu-first label for [action] (falls back to the raw name).
  static String labelUrdu(String action) => _labels[action]?.$1 ?? action;

  /// English label for [action] (falls back to the raw name).
  static String labelEnglish(String action) => _labels[action]?.$2 ?? action;

  static const Map<String, (String, String)> _labels = {
    login: ('لاگ ان', 'Login'),
    settingsUpdated: ('ترتیبات تبدیل', 'Settings updated'),
    accountCreated: ('اکاؤنٹ بنایا گیا', 'Account created'),
    studentCreated: ('طالب علم شامل', 'Student added'),
    studentUpdated: ('طالب علم تبدیل', 'Student updated'),
    studentDeleted: ('طالب علم حذف', 'Student deleted'),
    teacherCreated: ('استاد شامل', 'Teacher added'),
    teacherUpdated: ('استاد تبدیل', 'Teacher updated'),
    teacherDeleted: ('استاد حذف', 'Teacher deleted'),
    dataImported: ('ڈیٹا درآمد', 'Data imported'),
    feeCollected: ('فیس وصول', 'Fee collected'),
    feePaymentReversed: ('ادائیگی واپس', 'Fee payment reversed'),
    vouchersBulkGenerated: ('واؤچر بنائے گئے', 'Vouchers generated'),
    donationCreated: ('عطیہ درج', 'Donation recorded'),
    payrollFinalized: ('تنخواہ حتمی', 'Payroll finalized'),
    payrollPaid: ('تنخواہ ادا', 'Payroll paid'),
    examPublished: ('نتائج شائع', 'Exam published'),
    examUnpublished: ('نتائج غیر شائع', 'Exam unpublished'),
    studentsPromoted: ('طلبہ کی ترقی', 'Students promoted'),
  };
}

/// One audit row, ready to insert into `public.audit_logs`.
class AuditEntry {
  final String actorId;
  final String? actorEmail;
  final String? actorRole;
  final String action;
  final String entity;
  final String? entityId;
  final String? summary;

  const AuditEntry({
    required this.actorId,
    this.actorEmail,
    this.actorRole,
    required this.action,
    required this.entity,
    this.entityId,
    this.summary,
  });

  Map<String, dynamic> toRow() => {
        'actor_id': actorId,
        'actor_email': actorEmail,
        'actor_role': actorRole,
        'action': action,
        'entity': entity,
        'entity_id': entityId,
        'summary': summary,
      };
}

/// The signed-in actor, as resolved for an audit row.
typedef AuditActor = ({String id, String? email, String? role});

/// Where audit rows go. Injectable so tests can use a fake sink (and a
/// throwing sink) without a backend.
typedef AuditSink = Future<void> Function(AuditEntry entry);

/// Resolves the current actor, or null when nobody is signed in.
/// Injectable for tests.
typedef AuditActorResolver = Future<AuditActor?> Function();

class AuditLogger {
  final SupabaseClientService? supabaseService;
  final AuditSink? _sink;
  final AuditActorResolver? _actorResolver;

  AuditLogger({
    this.supabaseService,
    AuditSink? sink,
    AuditActorResolver? actorResolver,
  })  : _sink = sink,
        _actorResolver = actorResolver;

  /// Shared instance used by [log]. Datasources call the static [log]
  /// so wiring stays a one-liner with no constructor plumbing.
  static final AuditLogger instance = AuditLogger();

  /// Fire-and-forget audit write. Never throws, never blocks the caller
  /// on the network: the insert runs unawaited in the background.
  ///
  /// Example:
  /// ```dart
  /// AuditLogger.log(
  ///   AuditActions.feeCollected,
  ///   'fee_voucher',
  ///   entityId: voucher.id,
  ///   summary: 'Collected Rs 5,000 from Ahmed (Roll 12) via cash',
  /// );
  /// ```
  static void log(
    String action,
    String entity, {
    String? entityId,
    String? summary,
  }) {
    unawaited(instance.record(
      action,
      entity,
      entityId: entityId,
      summary: summary,
    ));
  }

  /// Awaitable form of [log] (used by tests). Still never throws.
  Future<void> record(
    String action,
    String entity, {
    String? entityId,
    String? summary,
  }) async {
    try {
      final actor = await _resolveActor();
      if (actor == null || actor.id.isEmpty) return; // not signed in
      final entry = AuditEntry(
        actorId: actor.id,
        actorEmail: actor.email,
        actorRole: actor.role,
        action: action,
        entity: entity,
        entityId: entityId,
        summary: _truncate(summary),
      );
      final sink = _sink ?? _supabaseSink;
      await sink(entry);
    } catch (_) {
      // Deliberately silent: pre-SQL (table missing), RLS denial,
      // offline, uninitialized Supabase — auditing must never break
      // the operation it describes.
    }
  }

  Future<void> _supabaseSink(AuditEntry entry) async {
    final client = resolveSupabaseClient(supabaseService);
    await client.from('audit_logs').insert(entry.toRow());
  }

  // --- actor resolution (cached per user id) ------------------------------

  AuditActor? _cachedActor;

  /// Drops the cached actor (e.g. after sign-out). The cache is keyed
  /// by user id, so a different user signing in is handled anyway.
  void resetActorCache() => _cachedActor = null;

  Future<AuditActor?> _resolveActor() async {
    final resolver = _actorResolver;
    if (resolver != null) return resolver();

    final client = resolveSupabaseClient(supabaseService);
    final user = client.auth.currentUser;
    if (user == null) {
      _cachedActor = null;
      return null;
    }
    final cached = _cachedActor;
    if (cached != null && cached.id == user.id) return cached;

    // Role/email from public.profiles (authoritative, same source as
    // login). If the lookup fails we still log with the auth email —
    // a missing role is better than a missing audit row.
    String? email = user.email;
    String? role;
    try {
      final profile = await client
          .from('profiles')
          .select('email, role')
          .eq('id', user.id)
          .maybeSingle();
      if (profile != null) {
        email = profile['email']?.toString() ?? email;
        role = profile['role']?.toString();
      }
    } catch (_) {
      // Keep auth email, role stays null.
    }
    final actor = (id: user.id, email: email, role: role);
    _cachedActor = actor;
    return actor;
  }

  static String? _truncate(String? summary) {
    if (summary == null) return null;
    final trimmed = summary.trim();
    if (trimmed.isEmpty) return null;
    // Keep rows small and snackbar-sized; the column is text, but an
    // audit summary is a one-liner, not a document.
    return trimmed.length <= 500 ? trimmed : '${trimmed.substring(0, 499)}…';
  }
}
