import 'package:equatable/equatable.dart';

/// A row of `public.profiles` as shown in the admin account list.
class AccountProfile extends Equatable {
  final String id;
  final String fullName;
  final String email;

  /// Raw role text from the database (admin/principal/accountant/teacher/
  /// parent/student). Kept as text so an unexpected value still displays
  /// instead of crashing the list.
  final String role;
  final DateTime? createdAt;

  const AccountProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.createdAt,
  });

  @override
  List<Object?> get props => [id, fullName, email, role, createdAt];
}

/// A student record that a new login can be linked to: a student login
/// via `students.user_id`, a parent login via parent_links rows
/// (Phase 3, many children). Separate from the Student entity, which
/// does not carry `user_id`.
class LinkableStudent extends Equatable {
  final String id;
  final String fullName;
  final String rollNumber;

  /// Currently linked login id, if any.
  final String? userId;

  const LinkableStudent({
    required this.id,
    required this.fullName,
    required this.rollNumber,
    this.userId,
  });

  bool get isLinked => userId != null && userId!.isNotEmpty;

  @override
  List<Object?> get props => [id, fullName, rollNumber, userId];
}

/// A teacher record that a new teacher login can be linked to
/// (`teachers.user_id`). Separate from the Teacher entity, which does not
/// carry `user_id`.
class LinkableTeacher extends Equatable {
  final String id;
  final String name;
  final String employeeId;
  final String status;

  /// Currently linked login id, if any.
  final String? userId;

  const LinkableTeacher({
    required this.id,
    required this.name,
    required this.employeeId,
    required this.status,
    this.userId,
  });

  bool get isLinked => userId != null && userId!.isNotEmpty;

  @override
  List<Object?> get props => [id, name, employeeId, status, userId];
}

/// Outcome of creating a login account.
class CreatedAccount extends Equatable {
  final String userId;

  /// True when Supabase returned no session for the new user, which means
  /// email confirmation is enabled and the user must confirm their email
  /// before they can sign in. The profile row and record link are still
  /// saved in that case.
  final bool confirmationPending;

  /// Phase 3: how many children were linked via parent_links when a
  /// parent account was created (0 for other roles / no selection).
  final int linkedChildrenCount;

  const CreatedAccount({
    required this.userId,
    required this.confirmationPending,
    this.linkedChildrenCount = 0,
  });

  @override
  List<Object?> get props => [userId, confirmationPending, linkedChildrenCount];
}

/// User-facing failure while creating an account. The message is safe to
/// show in a snackbar; for partial failures (auth user created but profile
/// or link failed) it names the new user id so the admin can repair the
/// row manually in the Supabase dashboard.
class AccountManagementException implements Exception {
  final String message;

  /// True when the failure is only that the Phase 3 `parent_links`
  /// table does not exist yet, so the UI can show a setup banner
  /// instead of treating it as a hard load failure.
  final bool isParentLinksTableMissing;

  const AccountManagementException(
    this.message, {
    this.isParentLinksTableMissing = false,
  });

  @override
  String toString() => message;
}
