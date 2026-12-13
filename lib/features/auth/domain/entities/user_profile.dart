import 'package:equatable/equatable.dart';

enum UserRole { admin, principal, teacher, accountant, student, parent }

class UserProfile extends Equatable {
  final String id;
  final String fullName;
  final String email;
  final UserRole role;

  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
  });

  @override
  List<Object?> get props => [id, fullName, email, role];
}
