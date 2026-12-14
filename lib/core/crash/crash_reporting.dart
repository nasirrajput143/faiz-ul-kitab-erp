import 'dart:async';

import 'package:sentry_flutter/sentry_flutter.dart';

/// Phase 7g crash reporting — prepared and GATED OFF by default.
///
/// Sentry only initializes when the app is built with a DSN:
/// `--dart-define=SENTRY_DSN=https://...@....ingest.sentry.io/...`
/// Without it, [initAndRun] simply runs the app and
/// [captureException] is a no-op, so the current release behaves
/// exactly as before and sends nothing anywhere.
///
/// Coordinator wiring in main.dart (replace the bare `runApp(...)`):
///
/// ```dart
/// await CrashReporting.initAndRun(() async {
///   WidgetsFlutterBinding.ensureInitialized();
///   // ... existing Supabase init ...
///   runApp(FaizUlKitabApp(authRepository: authRepository));
/// });
/// ```
///
/// Privacy defaults when enabled: `sendDefaultPii` stays false (no
/// IP / user identity attached), and performance tracing is off
/// (tracesSampleRate 0) — crash reports only. See
/// docs/play-store/privacy-policy.md, which already discloses this.
abstract final class CrashReporting {
  /// Build-time DSN. Empty in normal builds = reporting disabled.
  static const String sentryDsn = String.fromEnvironment('SENTRY_DSN');

  /// Optional environment tag, e.g. --dart-define=SENTRY_ENVIRONMENT=beta
  static const String environment = String.fromEnvironment(
    'SENTRY_ENVIRONMENT',
    defaultValue: 'production',
  );

  static bool get isEnabled => shouldEnable(sentryDsn);

  /// Pure gate check (unit-tested): only a non-empty DSN enables
  /// reporting.
  static bool shouldEnable(String dsn) => dsn.trim().isNotEmpty;

  /// Runs [appRunner] with Sentry initialized when a DSN is present,
  /// or plainly when it is not. If Sentry initialization itself
  /// fails, the app still runs — crash reporting must never become
  /// the crash.
  static Future<void> initAndRun(
    FutureOr<void> Function() appRunner, {
    String? dsnOverride,
  }) async {
    final dsn = dsnOverride ?? sentryDsn;
    if (!shouldEnable(dsn)) {
      await appRunner();
      return;
    }

    var appStarted = false;
    Future<void> guardedRunner() async {
      appStarted = true;
      await appRunner();
    }

    try {
      await SentryFlutter.init(
        (options) {
          options.dsn = dsn.trim();
          options.environment = environment;
          options.sendDefaultPii = false;
          options.tracesSampleRate = 0;
        },
        appRunner: guardedRunner,
      );
    } catch (_) {
      // Sentry failed before/while starting the app: if the runner
      // never ran, run it now without reporting.
      if (!appStarted) await appRunner();
    }
  }

  /// Reports [error] when reporting is enabled; a safe no-op
  /// otherwise. Never throws.
  static Future<void> captureException(
    Object error, {
    StackTrace? stackTrace,
    String? dsnOverride,
  }) async {
    if (!shouldEnable(dsnOverride ?? sentryDsn)) return;
    try {
      await Sentry.captureException(error, stackTrace: stackTrace);
    } catch (_) {
      // Reporting must never break the app.
    }
  }
}
