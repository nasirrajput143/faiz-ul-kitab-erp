import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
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

  /// Re-authenticate with [currentPassword], then set [newPassword]
  /// for the signed-in user. Throws a bilingual [Exception] with a
  /// user-friendly message on failure.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// Send a Supabase password-reset email to [email].
  Future<void> requestPasswordReset({required String email});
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
    final profile = await _profileForUser(user, email);
    // Phase 7c audit (fire-and-forget, silent pre-SQL).
    AuditLogger.log(
      AuditActions.login,
      'auth',
      entityId: user.id,
      summary: '${profile.email} (${profile.role.name}) signed in',
    );
    return profile;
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

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw Exception(
        'نیا پاس ورڈ کم از کم 6 حروف کا ہونا چاہیے۔ '
        'New password must be at least 6 characters.',
      );
    }
    final user = _client.auth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw Exception(
        'آپ لاگ ان نہیں ہیں۔ دوبارہ لاگ ان کر کے کوشش کریں۔ '
        'You are not signed in. Please sign in again and retry.',
      );
    }
    // Re-authentication: prove the current password before changing it.
    try {
      await _client.auth.signInWithPassword(
        email: email,
        password: currentPassword,
      );
    } on AuthException {
      throw Exception(
        'موجودہ پاس ورڈ درست نہیں ہے۔ '
        'Current password is incorrect.',
      );
    }
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } on AuthException catch (e) {
      throw Exception(
        'پاس ورڈ تبدیل نہیں ہو سکا: ${e.message} '
        '(Password could not be changed.)',
      );
    }
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } on AuthException catch (e) {
      throw Exception(
        'ری سیٹ ای میل نہیں بھیجی جا سکی: ${e.message} '
        '(Reset email could not be sent. Supabase built-in email is '
        'rate-limited; please wait a while and try again.)',
      );
    }
  }
}
