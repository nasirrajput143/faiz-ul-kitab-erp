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

/// A student record that a new student/parent login can be linked to
/// (`students.user_id`). Separate from the Student entity, which does not
/// carry `user_id`.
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

  const CreatedAccount({
    required this.userId,
    required this.confirmationPending,
  });

  @override
  List<Object?> get props => [userId, confirmationPending];
}

/// User-facing failure while creating an account. The message is safe to
/// show in a snackbar; for partial failures (auth user created but profile
/// or link failed) it names the new user id so the admin can repair the
/// row manually in the Supabase dashboard.
class AccountManagementException implements Exception {
  final String message;

  const AccountManagementException(this.message);

  @override
  String toString() => message;
}
