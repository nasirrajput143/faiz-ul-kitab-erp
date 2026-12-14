import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/audit/audit_setup.dart';
import 'package:faiz_ul_kitab/core/crash/crash_reporting.dart';
import 'package:faiz_ul_kitab/core/push/push_service.dart';

void main() {
  group('AuditActions constants', () {
    test('all actions are unique snake_case names with labels', () {
      expect(AuditActions.all.toSet().length, AuditActions.all.length);
      for (final action in AuditActions.all) {
        expect(action, matches(RegExp(r'^[a-z]+(_[a-z]+)*$')), reason: action);
        expect(AuditActions.labelUrdu(action), isNot(action),
            reason: 'Urdu label for $action');
        expect(AuditActions.labelEnglish(action), isNot(action),
            reason: 'English label for $action');
      }
    });

    test('wired actions exist', () {
      expect(
        AuditActions.all,
        containsAll([
          AuditActions.login,
          AuditActions.settingsUpdated,
          AuditActions.accountCreated,
          AuditActions.payrollFinalized,
          AuditActions.payrollPaid,
          AuditActions.examPublished,
          AuditActions.examUnpublished,
          AuditActions.studentsPromoted,
          AuditActions.feeCollected,
          AuditActions.feePaymentReversed,
          AuditActions.vouchersBulkGenerated,
          AuditActions.donationCreated,
        ]),
      );
    });
  });

  group('AuditLogger', () {
    test('records an entry with the resolved actor', () async {
      final entries = <AuditEntry>[];
      final logger = AuditLogger(
        sink: (entry) async => entries.add(entry),
        actorResolver: () async =>
            (id: 'user-1', email: 'admin@example.com', role: 'admin'),
      );

      await logger.record(
        AuditActions.feeCollected,
        'fee_voucher',
        entityId: 'voucher-9',
        summary: 'Collected Rs 5000',
      );

      expect(entries, hasLength(1));
      final row = entries.single.toRow();
      expect(row['actor_id'], 'user-1');
      expect(row['actor_email'], 'admin@example.com');
      expect(row['actor_role'], 'admin');
      expect(row['action'], 'fee_collected');
      expect(row['entity'], 'fee_voucher');
      expect(row['entity_id'], 'voucher-9');
      expect(row['summary'], 'Collected Rs 5000');
    });

    test('no-op when nobody is signed in', () async {
      var sinkCalled = false;
      final logger = AuditLogger(
        sink: (_) async => sinkCalled = true,
        actorResolver: () async => null,
      );

      await logger.record(AuditActions.login, 'auth');

      expect(sinkCalled, isFalse);
    });

    test('never throws when the sink fails (e.g. table missing)', () async {
      final logger = AuditLogger(
        sink: (_) async => throw const PostgrestException(
          message: 'Could not find the table public.audit_logs',
          code: 'PGRST205',
        ),
        actorResolver: () async => (id: 'user-1', email: null, role: null),
      );

      // Must complete normally — auditing never breaks the operation.
      await logger.record(AuditActions.login, 'auth');
    });

    test('never throws when actor resolution fails', () async {
      final logger = AuditLogger(
        sink: (_) async {},
        actorResolver: () async => throw StateError('not initialized'),
      );

      await logger.record(AuditActions.login, 'auth');
    });

    test('default logger is a silent no-op without Supabase', () async {
      // No Supabase.initialize in tests: resolveSupabaseClient throws
      // StateError internally and record() must swallow it.
      await AuditLogger().record(AuditActions.login, 'auth');
      AuditLogger.log(AuditActions.login, 'auth');
    });

    test('summary is truncated to a one-liner', () async {
      AuditEntry? captured;
      final logger = AuditLogger(
        sink: (entry) async => captured = entry,
        actorResolver: () async => (id: 'user-1', email: null, role: 'admin'),
      );

      await logger.record(
        AuditActions.settingsUpdated,
        'institution_settings',
        summary: 'x' * 900,
      );

      expect(captured!.summary!.length, lessThanOrEqualTo(500));
    });
  });

  group('Phase 7 audit setup detection', () {
    test('missing audit_logs table is setup-missing', () {
      const error = PostgrestException(
        message: "Could not find the table 'public.audit_logs' in the "
            'schema cache',
        code: 'PGRST205',
      );
      expect(isPhase7AuditSetupMissing(error), isTrue);
    });

    test('RLS denial is not setup-missing', () {
      const error = PostgrestException(
        message: 'new row violates row-level security policy for '
            'table "audit_logs"',
        code: '42501',
      );
      expect(isPhase7AuditSetupMissing(error), isFalse);
    });

    test('unrelated missing table is not Phase 7 setup', () {
      const error = PostgrestException(
        message: "Could not find the table 'public.classes'",
        code: 'PGRST205',
      );
      expect(isPhase7AuditSetupMissing(error), isFalse);
    });
  });

  group('PushService gate', () {
    test('flag off -> notConfigured without touching Firebase', () async {
      var firebaseTouched = false;
      final push = PushService(
        enabled: false,
        firebaseInitializer: () async => firebaseTouched = true,
      );

      final status = await push.initialize();

      expect(status, PushStatus.notConfigured);
      expect(push.status, PushStatus.notConfigured);
      expect(firebaseTouched, isFalse);
      expect(push.currentToken, isNull);
    });

    test('flag on + Firebase failure -> error state, never throws', () async {
      final push = PushService(
        enabled: true,
        firebaseInitializer: () async =>
            throw Exception('google-services.json missing'),
      );

      final status = await push.initialize();

      expect(status, PushStatus.error);
      expect(push.lastError, contains('google-services.json'));
    });

    test('flag on + working Firebase -> configured, token saved', () async {
      String? savedToken;
      final push = PushService(
        enabled: true,
        firebaseInitializer: () async {},
        tokenProvider: () async => 'token-abc',
        tokenSaver: (token) async => savedToken = token,
      );

      final status = await push.initialize();

      expect(status, PushStatus.configured);
      expect(push.currentToken, 'token-abc');
      expect(savedToken, 'token-abc');
    });

    test('token save failure does not break configured state', () async {
      final push = PushService(
        enabled: true,
        firebaseInitializer: () async {},
        tokenProvider: () async => 'token-abc',
        tokenSaver: (_) async => throw Exception('device_tokens missing'),
      );

      final status = await push.initialize();

      expect(status, PushStatus.configured);
      // And re-registering after login is equally safe.
      await push.registerTokenForCurrentUser();
    });

    test('registerTokenForCurrentUser is a no-op when not configured',
        () async {
      var saverCalled = false;
      final push = PushService(
        enabled: false,
        tokenSaver: (_) async => saverCalled = true,
      );

      await push.registerTokenForCurrentUser();

      expect(saverCalled, isFalse);
    });

    test('foreground messages are delivered on the stream', () async {
      final push = PushService(enabled: false);
      final received = <PushNotificationMessage>[];
      final subscription = push.foregroundMessages.listen(received.add);

      push.debugEmitForegroundMessage(
        const PushNotificationMessage(title: 'نوٹس', body: 'تفصیل'),
      );
      await Future<void>.delayed(Duration.zero);

      expect(received, hasLength(1));
      expect(received.single.title, 'نوٹس');
      await subscription.cancel();
    });
  });

  group('CrashReporting gate', () {
    test('empty DSN disables reporting', () {
      expect(CrashReporting.shouldEnable(''), isFalse);
      expect(CrashReporting.shouldEnable('   '), isFalse);
      expect(
        CrashReporting.shouldEnable('https://key@o0.ingest.sentry.io/1'),
        isTrue,
      );
      // Default build has no DSN compiled in.
      expect(CrashReporting.isEnabled, isFalse);
    });

    test('initAndRun without DSN just runs the app', () async {
      var ran = false;
      await CrashReporting.initAndRun(
        () async => ran = true,
        dsnOverride: '',
      );
      expect(ran, isTrue);
    });

    test('captureException without DSN is a safe no-op', () async {
      await CrashReporting.captureException(
        Exception('boom'),
        stackTrace: StackTrace.current,
        dsnOverride: '',
      );
      await CrashReporting.captureException(Exception('boom'));
    });
  });
}
