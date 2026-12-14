import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Offline read cache (Phase 7).
///
/// A tiny JSON cache on top of [SharedPreferences]: each entry stores
/// `{savedAt: <iso8601>, payload: <any JSON value>}` under a namespaced
/// key. List screens cache their last successful first page; when a
/// later fetch fails (no internet) they show the cached page with an
/// [OfflineBanner] instead of an error.
///
/// Honest limits: this is a read-only convenience copy. Writes still
/// need internet — nothing is queued or synced later. Payloads are
/// capped ([OfflineCache.maxPayloadBytes]) so a huge list cannot bloat
/// the preferences file; oversized payloads are simply not cached.
class CacheEntry {
  final String key;
  final DateTime savedAt;

  /// The decoded JSON payload (Map / List / num / String / bool / null).
  final Object? payload;

  const CacheEntry({
    required this.key,
    required this.savedAt,
    required this.payload,
  });

  Duration age(DateTime now) => now.difference(savedAt);

  /// True when the entry is older than [maxAge] at [now] (or was saved
  /// in the future, e.g. after a clock change — treat as untrusted).
  bool isStale(Duration maxAge, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final age = at.difference(savedAt);
    return age.isNegative || age > maxAge;
  }

  bool isFresh(Duration maxAge, {DateTime? now}) => !isStale(maxAge, now: now);
}

class OfflineCache {
  /// Key prefix so cache entries never collide with other preferences.
  static const String keyPrefix = 'offline_cache.v1.';

  /// Refuse to store payloads larger than this (UTF-8 bytes of JSON).
  static const int maxPayloadBytes = 512 * 1024;

  /// Default freshness window used by list screens for the "last
  /// updated" label. Cached data older than this is still shown when
  /// offline (with its age), it is just labelled stale.
  static const Duration defaultMaxAge = Duration(hours: 24);

  final Future<SharedPreferences> Function() _prefs;

  /// Upper bound for platform-store access. A cache that cannot answer
  /// quickly (e.g. no platform channel in tests) must never leave a
  /// screen spinning: reads/writes give up and report "no cache".
  static const Duration _storeTimeout = Duration(seconds: 3);

  Future<SharedPreferences> _store() => _prefs().timeout(_storeTimeout);

  OfflineCache({Future<SharedPreferences> Function()? prefsProvider})
      : _prefs = prefsProvider ?? SharedPreferences.getInstance;

  String _fullKey(String key) => '$keyPrefix$key';

  /// Stores [payload] (must be JSON-encodable) under [key].
  /// Returns false — without throwing — when the payload is too large
  /// or the platform store is unavailable.
  Future<bool> save(String key, Object? payload, {DateTime? savedAt}) async {
    try {
      final encoded = jsonEncode({
        'savedAt': (savedAt ?? DateTime.now()).toIso8601String(),
        'payload': payload,
      });
      if (utf8.encode(encoded).length > maxPayloadBytes) return false;
      final prefs = await _store();
      return await prefs.setString(_fullKey(key), encoded);
    } catch (_) {
      return false;
    }
  }

  /// Reads the entry for [key], or null when absent/corrupt/unavailable.
  /// Never throws: a broken cache must not break the screen.
  Future<CacheEntry?> read(String key) async {
    try {
      final prefs = await _store();
      final raw = prefs.getString(_fullKey(key));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final savedAt = DateTime.tryParse(decoded['savedAt']?.toString() ?? '');
      if (savedAt == null) return null;
      return CacheEntry(
        key: key,
        savedAt: savedAt,
        payload: decoded['payload'],
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> remove(String key) async {
    try {
      final prefs = await _store();
      await prefs.remove(_fullKey(key));
    } catch (_) {
      // Best effort only.
    }
  }
}

/// Well-known cache keys, shared so writers/readers cannot drift apart.
abstract final class OfflineCacheKeys {
  static const String studentListFirstPage = 'students.page1';
  static const String feeVoucherListFirstPage = 'fee_vouchers.page1';
  static const String expenseLedgerFirstPage = 'expenses.page1';
  static const String dashboardSummary = 'dashboard.summary';
}

/// Cache API for the dashboard (wiring is the coordinator's, Phase 7):
///
/// ```dart
/// await DashboardCache.save({'students': 120, 'teachers': 14, ...});
/// final entry = await DashboardCache.read(); // CacheEntry? with savedAt
/// ```
///
/// The summary is a plain JSON map of whatever headline numbers the
/// dashboard shows; [OfflineBanner] / [LastUpdatedLabel] from
/// offline_banner.dart render its age.
abstract final class DashboardCache {
  static final OfflineCache _cache = OfflineCache();

  static Future<bool> save(Map<String, Object?> summary, {DateTime? savedAt}) =>
      _cache.save(OfflineCacheKeys.dashboardSummary, summary, savedAt: savedAt);

  static Future<CacheEntry?> read() =>
      _cache.read(OfflineCacheKeys.dashboardSummary);
}

/// Human age label, Urdu first then English, e.g.
/// `5 منٹ پہلے / 5 min ago`, `2 گھنٹے پہلے / 2 hr ago`,
/// `3 دن پہلے / 3 days ago`, `ابھی / just now`.
String formatCacheAge(DateTime savedAt, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final diff = at.difference(savedAt);
  if (diff.isNegative || diff.inMinutes < 1) return 'ابھی / just now';
  if (diff.inMinutes < 60) {
    final m = diff.inMinutes;
    return '$m منٹ پہلے / $m min ago';
  }
  if (diff.inHours < 24) {
    final h = diff.inHours;
    return '$h گھنٹے پہلے / $h hr ago';
  }
  final d = diff.inDays;
  return '$d دن پہلے / $d ${d == 1 ? 'day' : 'days'} ago';
}
