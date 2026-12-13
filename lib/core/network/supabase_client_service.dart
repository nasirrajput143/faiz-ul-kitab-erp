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
// ignore_for_file: deprecated_member_use
