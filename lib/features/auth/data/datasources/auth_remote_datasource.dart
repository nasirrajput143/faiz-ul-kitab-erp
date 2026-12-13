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

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final SupabaseClientService? supabaseService;
  UserProfileModel? _mockUser;

  AuthRemoteDataSourceImpl({this.supabaseService});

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

  UserRole _resolveMockRole(String email) {
    final lowerEmail = email.toLowerCase();
    if (lowerEmail.contains('teacher')) return UserRole.teacher;
    if (lowerEmail.contains('student')) return UserRole.student;
    if (lowerEmail.contains('parent')) return UserRole.parent;
    if (lowerEmail.contains('accountant')) return UserRole.accountant;
    if (lowerEmail.contains('principal')) return UserRole.principal;
    if (lowerEmail.contains('admin')) return UserRole.admin;

    // Never default unknown email to admin. Default to least privilege student.
    return UserRole.student;
  }

  @override
  Future<UserProfileModel> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final response = await supabaseService!.client.auth.signInWithPassword(
          email: email,
          password: password,
        );

        final user = response.user;
        if (user == null) {
          throw Exception('Sign in failed: User returned was null.');
        }

        // Authoritative role resolution: Query public.profiles directly.
        // Never rely on client-controllable user_metadata or email heuristics for production.
        Map<String, dynamic>? profile;
        try {
          profile = await supabaseService!.client
              .from('profiles')
              .select('id, full_name, email, role')
              .eq('id', user.id)
              .maybeSingle();
        } catch (e) {
          throw Exception('Failed to retrieve user profile from database: ${e.toString()}');
        }

        if (profile == null) {
          throw Exception(
            'Access denied: No authorized profile record found in database for this account. Please contact the administrator.',
          );
        }

        final roleStr = profile['role'] as String?;
        final resolvedRole = _parseRole(roleStr);
        final fullName = profile['full_name'] as String? ?? email.split('@').first;

        return UserProfileModel(
          id: user.id,
          fullName: fullName,
          email: profile['email'] as String? ?? user.email ?? email,
          role: resolvedRole,
        );
      } on AuthException catch (e) {
        throw Exception(e.message);
      } catch (e) {
        throw Exception(e.toString().replaceAll('Exception: ', ''));
      }
    }

    // Fallback for offline/test environments without active Supabase credentials
    if (password.length < 6) {
      throw Exception('Invalid credentials: Password must be at least 6 characters.');
    }
    final resolvedRole = _resolveMockRole(email);
    _mockUser = UserProfileModel(
      id: 'usr_${email.hashCode}',
      fullName: resolvedRole == UserRole.teacher
          ? 'Teacher Staff Member'
          : resolvedRole == UserRole.student
              ? 'Student Account'
              : resolvedRole == UserRole.parent
                  ? 'Parent Account'
                  : resolvedRole == UserRole.accountant
                      ? 'Finance Accountant'
                      : resolvedRole == UserRole.principal
                          ? 'Principal Office'
                          : 'Administrator',
      email: email,
      role: resolvedRole,
    );
    return _mockUser!;
  }

  @override
  Future<void> signOut() async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        await supabaseService!.client.auth.signOut();
      } catch (_) {}
    }
    _mockUser = null;
  }

  @override
  Future<UserProfileModel?> getCurrentUser() async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      final user = supabaseService!.client.auth.currentUser;
      if (user != null) {
        try {
          final profile = await supabaseService!.client
              .from('profiles')
              .select('id, full_name, email, role')
              .eq('id', user.id)
              .maybeSingle();

          if (profile != null) {
            final roleStr = profile['role'] as String?;
            return UserProfileModel(
              id: user.id,
              fullName: profile['full_name'] as String? ??
                  user.email?.split('@').first ??
                  'Authenticated User',
              email: profile['email'] as String? ?? user.email ?? '',
              role: _parseRole(roleStr),
            );
          }
        } catch (_) {}
        // If profile query fails or profile does not exist, do not return an unauthorized session
        return null;
      }
      return null;
    }
    return _mockUser;
  }
}
