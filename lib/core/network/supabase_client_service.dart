import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseClientService {
  final String supabaseUrl;
  final String supabaseAnonKey;

  SupabaseClientService({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
  });

  bool get isInitialized =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  SupabaseClient get client => Supabase.instance.client;

  Future<void> initialize() async {
    if (isInitialized) {
      try {
        // ignore: deprecated_member_use
        await Supabase.initialize(
          url: supabaseUrl,
          anonKey: supabaseAnonKey,
        );
      } catch (_) {
        // If already initialized, ignore error
      }
    }
  }
}

/// Returns the live Supabase client, or throws a clear [StateError] when
/// Supabase has not been initialized.
///
/// Phase 1 rule: datasources must never silently fall back to demo/mock
/// data. If the backend is unavailable, the error surfaces in the UI.
SupabaseClient resolveSupabaseClient(SupabaseClientService? service) {
  try {
    if (service != null && service.isInitialized) {
      return service.client;
    }
    return Supabase.instance.client;
  } catch (_) {
    throw StateError(
      'Supabase is not initialized. Check the app configuration and '
      'internet connection, then try again.',
    );
  }
}

/// True when [value] looks like a Postgres uuid. Used to decide whether an
/// id generated in the UI may be sent to a uuid column, and whether an
/// `id.eq.` filter is safe to run.
bool isUuidValue(String value) {
  return RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  ).hasMatch(value.trim());
}
