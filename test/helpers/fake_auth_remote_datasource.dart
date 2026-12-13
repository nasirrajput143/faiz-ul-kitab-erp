import 'package:faiz_ul_kitab/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/data/models/user_profile_model.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

/// Test double for auth. Phase 1 removed the production mock-auth
/// fallback, so tests that need a signed-in user use this fake instead
/// of relying on the real datasource accepting any credentials.
class FakeAuthRemoteDataSource implements AuthRemoteDataSource {
  UserProfileModel? _currentUser;

  final UserRole roleOnSignIn;
  final String fullNameOnSignIn;

  FakeAuthRemoteDataSource({
    this.roleOnSignIn = UserRole.teacher,
    this.fullNameOnSignIn = 'Test User',
  });

  @override
  Future<UserProfileModel> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (password.length < 6) {
      throw Exception(
          'Invalid credentials: Password must be at least 6 characters.');
    }
    _currentUser = UserProfileModel(
      id: 'test-user-1',
      fullName: fullNameOnSignIn,
      email: email,
      role: roleOnSignIn,
    );
    return _currentUser!;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
  }

  @override
  Future<UserProfileModel?> getCurrentUser() async => _currentUser;

  String? lastPasswordResetEmail;
  String? changedPasswordTo;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (currentPassword.length < 6) {
      throw Exception('Current password is incorrect.');
    }
    changedPasswordTo = newPassword;
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {
    lastPasswordResetEmail = email;
  }
}
