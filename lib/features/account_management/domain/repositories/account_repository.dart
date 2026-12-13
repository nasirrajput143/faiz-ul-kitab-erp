import 'package:faiz_ul_kitab/features/account_management/domain/entities/account_management.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/entities/parent_link.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

abstract class AccountRepository {
  Future<CreatedAccount> createAccount({
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? linkStudentId,
    String? linkTeacherId,

    /// Phase 3: children to link via parent_links (parent role only).
    List<String> linkStudentIds = const [],
  });

  Future<List<AccountProfile>> listProfiles();
  Future<List<LinkableStudent>> listLinkableStudents();
  Future<List<LinkableTeacher>> listLinkableTeachers();

  /// All parent_links rows (Phase 3), child names filled in.
  Future<List<ParentLink>> listParentLinks();

  /// Link more children to an existing parent login.
  Future<int> addParentLinks({
    required String parentUserId,
    required List<String> studentIds,
  });

  /// Unlink one child from a parent login.
  Future<void> removeParentLink({
    required String parentUserId,
    required String studentId,
  });

  /// Clear a legacy pre-Phase-3 `students.user_id` parent link.
  Future<void> clearLegacyParentLink({
    required String parentUserId,
    required String studentId,
  });
}
