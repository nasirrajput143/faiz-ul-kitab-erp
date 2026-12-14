import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';

/// Phase 7f push notifications — prepared and GATED OFF by default.
///
/// Nothing here runs unless the app is built with
/// `--dart-define=PUSH_ENABLED=true` AND a real Firebase project has
/// been connected (google-services.json in android/app/ + the Gradle
/// plugin lines). Full step-by-step: docs/PUSH_SETUP.md.
///
/// Safety contract:
///   * Flag off  -> [initialize] returns immediately with
///     [PushStatus.notConfigured]; Firebase is never touched, so the
///     app cannot crash for lack of google-services.json.
///   * Flag on but Firebase not set up / broken -> [PushStatus.error],
///     error kept in [lastError], app keeps running. Never throws.
///   * Flag on and working -> permission is requested, the FCM token
///     is upserted into `device_tokens` for the signed-in user
///     (supabase/phase7_parts/c_audit_push.sql), token refreshes are
///     saved, and foreground messages are delivered on
///     [foregroundMessages] for an in-app banner (there is deliberately
///     no flutter_local_notifications dependency; when the app is in
///     the background/closed, Android shows the FCM notification
///     itself).

/// Build-time gate. `const bool.fromEnvironment` so a normal release
/// build (no dart-define) has push completely compiled to "off".
const bool pushEnabledFlag = bool.fromEnvironment('PUSH_ENABLED');

enum PushStatus {
  /// PUSH_ENABLED was not set at build time (the default). Push is
  /// simply not part of this build yet.
  notConfigured,

  /// Firebase initialized; permission/token handling is live.
  configured,

  /// PUSH_ENABLED was set but Firebase failed to initialize (usually
  /// google-services.json missing or mismatched). App unaffected.
  error,
}

/// A push message received while the app is in the foreground.
class PushNotificationMessage {
  final String title;
  final String body;

  /// Data payload from the sender (e.g. {'type': 'notice', ...}).
  final Map<String, String> data;

  const PushNotificationMessage({
    required this.title,
    required this.body,
    this.data = const {},
  });
}

/// Injectable seams so the state logic is unit-testable without
/// Firebase or Supabase.
typedef PushFirebaseInitializer = Future<void> Function();
typedef PushTokenProvider = Future<String?> Function();
typedef PushTokenSaver = Future<void> Function(String token);

class PushService {
  final bool enabled;
  final SupabaseClientService? supabaseService;
  final PushFirebaseInitializer? _firebaseInitializer;
  final PushTokenProvider? _tokenProvider;
  final PushTokenSaver? _tokenSaver;

  PushService({
    this.enabled = pushEnabledFlag,
    this.supabaseService,
    PushFirebaseInitializer? firebaseInitializer,
    PushTokenProvider? tokenProvider,
    PushTokenSaver? tokenSaver,
  })  : _firebaseInitializer = firebaseInitializer,
        _tokenProvider = tokenProvider,
        _tokenSaver = tokenSaver;

  /// Shared instance for app wiring (main.dart / settings widget).
  static final PushService instance = PushService();

  final ValueNotifier<PushStatus> statusNotifier =
      ValueNotifier<PushStatus>(PushStatus.notConfigured);

  PushStatus get status => statusNotifier.value;

  /// Last initialization error, for the settings status widget.
  /// Null unless [status] is [PushStatus.error].
  String? lastError;

  /// Most recent FCM token for this device, once known.
  String? currentToken;

  final StreamController<PushNotificationMessage> _foregroundController =
      StreamController<PushNotificationMessage>.broadcast();

  /// Foreground push messages. The app shell can listen and show an
  /// in-app banner (see showPushForegroundBanner in
  /// push_status_widget.dart). Background/closed-app notifications
  /// are displayed by Android/FCM directly and do not come here.
  Stream<PushNotificationMessage> get foregroundMessages =>
      _foregroundController.stream;

  StreamSubscription<RemoteMessage>? _messageSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;
  bool _initializeAttempted = false;

  /// Call once at startup (after Supabase init). Safe to call when
  /// push is not configured; never throws.
  Future<PushStatus> initialize() async {
    if (!enabled) {
      // Gate closed: do not touch Firebase at all. This is what makes
      // the current release (no google-services.json) crash-proof.
      statusNotifier.value = PushStatus.notConfigured;
      return status;
    }
    if (_initializeAttempted) return status;
    _initializeAttempted = true;

    try {
      final initializer = _firebaseInitializer ?? _defaultFirebaseInit;
      await initializer();
    } catch (e) {
      // Missing/mismatched google-services.json lands here.
      lastError = e.toString();
      statusNotifier.value = PushStatus.error;
      return status;
    }

    statusNotifier.value = PushStatus.configured;
    lastError = null;

    // Permission + token + listeners are best-effort: a denied
    // permission or a missing device_tokens table (Phase 7 SQL not
    // run yet) must not turn a working app into an error state.
    try {
      await _requestPermissionAndRegister();
    } catch (_) {
      // Token registration retries on next login / token refresh.
    }
    _listenForForegroundMessages();
    _listenForTokenRefresh();
    return status;
  }

  Future<void> _defaultFirebaseInit() async {
    await Firebase.initializeApp();
  }

  Future<void> _requestPermissionAndRegister() async {
    final provider = _tokenProvider ?? _defaultTokenProvider;
    final token = await provider();
    if (token == null || token.isEmpty) return;
    currentToken = token;
    await _saveToken(token);
  }

  Future<String?> _defaultTokenProvider() async {
    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      return null;
    }
    // Classic FCM registration token: this is what the send-push Edge
    // Function targets via FCM HTTP v1 `message.token`. (The newer
    // register()/onRegistered FID flow is not used yet.)
    // ignore: deprecated_member_use
    return messaging.getToken();
  }

  /// Saves the current token for whoever is signed in now. Call after
  /// login (the token may have been fetched before sign-in, when
  /// there was no user to attach it to). No-op unless configured;
  /// never throws.
  Future<void> registerTokenForCurrentUser() async {
    if (status != PushStatus.configured) return;
    try {
      final token =
          currentToken ?? await (_tokenProvider ?? _defaultTokenProvider)();
      if (token == null || token.isEmpty) return;
      currentToken = token;
      await _saveToken(token);
    } catch (_) {
      // Silent: push registration must never disturb login.
    }
  }

  Future<void> _saveToken(String token) async {
    final saver = _tokenSaver ?? _defaultTokenSaver;
    await saver(token);
  }

  Future<void> _defaultTokenSaver(String token) async {
    final client = resolveSupabaseClient(supabaseService);
    final user = client.auth.currentUser;
    if (user == null) return; // registerTokenForCurrentUser retries
    await client.from('device_tokens').upsert(
      {
        'user_id': user.id,
        'token': token,
        'platform': defaultTargetPlatform.name,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'token',
    );
  }

  void _listenForForegroundMessages() {
    if (_firebaseInitializer != null) return; // test seam: no Firebase
    _messageSubscription ??=
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      _foregroundController.add(PushNotificationMessage(
        title: notification?.title ?? message.data['title']?.toString() ?? '',
        body: notification?.body ?? message.data['body']?.toString() ?? '',
        data: message.data.map(
          (key, value) => MapEntry(key, value.toString()),
        ),
      ));
    });
  }

  void _listenForTokenRefresh() {
    if (_firebaseInitializer != null) return; // test seam: no Firebase
    _tokenRefreshSubscription ??=
        // ignore: deprecated_member_use
        FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      currentToken = token;
      unawaited(_saveToken(token).catchError((_) {}));
    });
  }

  /// Test/debug helper: push a fake foreground message.
  @visibleForTesting
  void debugEmitForegroundMessage(PushNotificationMessage message) {
    _foregroundController.add(message);
  }

  Future<void> dispose() async {
    await _messageSubscription?.cancel();
    await _tokenRefreshSubscription?.cancel();
    await _foregroundController.close();
    statusNotifier.dispose();
  }
}
