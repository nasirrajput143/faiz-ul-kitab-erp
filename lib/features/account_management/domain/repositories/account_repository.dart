import 'package:faiz_ul_kitab/features/account_management/domain/entities/account_management.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

abstract class AccountRepository {
  Future<CreatedAccount> createAccount({
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? linkStudentId,
    String? linkTeacherId,
  });

  Future<List<AccountProfile>> listProfiles();
  Future<List<LinkableStudent>> listLinkableStudents();
  Future<List<LinkableTeacher>> listLinkableTeachers();
}
