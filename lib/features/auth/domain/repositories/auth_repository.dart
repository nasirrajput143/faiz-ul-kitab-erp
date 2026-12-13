import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

abstract class AuthRepository {
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<UserProfile?> getCurrentUser();
}
