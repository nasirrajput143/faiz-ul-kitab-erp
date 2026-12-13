import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

abstract class AuthRepository {
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<UserProfile?> getCurrentUser();

  /// Phase 5: change the signed-in user's own password. The current
  /// password is re-verified (re-authentication) before the update, so a
  /// borrowed unlocked phone cannot silently take over the account.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// Phase 5: ask Supabase Auth to email a password-reset link to
  /// [email]. Supabase answers success even when no account exists for
  /// the address (so accounts cannot be probed), therefore callers must
  /// word the confirmation conditionally ("if an account exists...").
  Future<void> requestPasswordReset({required String email});
}
