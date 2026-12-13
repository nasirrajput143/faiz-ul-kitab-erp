import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/auth/data/models/user_profile_model.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

abstract class AuthRemoteDataSource {
  Future<UserProfileModel> signInWithEmail({
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<UserProfileModel?> getCurrentUser();
}

/// Real Supabase authentication only.
///
/// Phase 1 removed the mock-auth fallback that accepted any email with a
/// 6+ character password when Supabase was unavailable and guessed the
/// role from the email text. Login now always goes through Supabase Auth,
/// and the role always comes from the public.profiles table.
class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final SupabaseClientService? supabaseService;

  AuthRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  static UserRole _parseRole(String? roleStr) {
    switch (roleStr?.toLowerCase().trim()) {
      case 'admin':
        return UserRole.admin;
      case 'principal':
        return UserRole.principal;
      case 'accountant':
        return UserRole.accountant;
      case 'teacher':
        return UserRole.teacher;
      case 'parent':
        return UserRole.parent;
      case 'student':
        return UserRole.student;
      default:
        return UserRole.student; // Least privilege fallback, never admin
    }
  }

  Future<UserProfileModel> _profileForUser(User user, String email) async {
    // Authoritative role resolution: query public.profiles directly.
    // Never rely on client-controllable user_metadata or email heuristics.
    final Map<String, dynamic>? profile;
    try {
      profile = await _client
          .from('profiles')
          .select('id, full_name, email, role')
          .eq('id', user.id)
          .maybeSingle();
    } catch (e) {
      throw Exception('Failed to retrieve user profile from database: $e');
    }

    if (profile == null) {
      throw Exception(
        'Access denied: No authorized profile record found in database '
        'for this account. Please contact the administrator.',
      );
    }

    return UserProfileModel(
      id: user.id,
      fullName: profile['full_name'] as String? ?? email.split('@').first,
      email: profile['email'] as String? ?? user.email ?? email,
      role: _parseRole(profile['role'] as String?),
    );
  }

  @override
  Future<UserProfileModel> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final AuthResponse response;
    try {
      response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
    } on AuthException catch (e) {
      throw Exception(e.message);
    }

    final user = response.user;
    if (user == null) {
      throw Exception('Sign in failed: User returned was null.');
    }
    return _profileForUser(user, email);
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  @override
  Future<UserProfileModel?> getCurrentUser() async {
    final SupabaseClient client;
    try {
      client = _client;
    } on StateError {
      // Backend not initialized: there is no session to restore.
      return null;
    }
    final user = client.auth.currentUser;
    if (user == null) return null;
    // Throws (rather than returning a guessed session) when the profile
    // is missing or unreadable; AuthBloc surfaces this as an error state.
    return _profileForUser(user, user.email ?? '');
  }
}
