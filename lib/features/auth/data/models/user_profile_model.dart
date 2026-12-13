import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

class UserProfileModel extends UserProfile {
  const UserProfileModel({
    required super.id,
    required super.fullName,
    required super.email,
    required super.role,
  });

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    return UserProfileModel(
      id: json['id'] as String? ?? 'usr_1',
      fullName: json['full_name'] as String? ?? 'Administrator',
      email: json['email'] as String? ?? 'admin@faizulkitab.edu.pk',
      role: _parseRole(json['role'] as String?),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'email': email,
      'role': role.name,
    };
  }

  static UserRole _parseRole(String? roleStr) {
    switch (roleStr) {
      case 'principal':
        return UserRole.principal;
      case 'teacher':
        return UserRole.teacher;
      case 'accountant':
        return UserRole.accountant;
      case 'student':
        return UserRole.student;
      case 'parent':
        return UserRole.parent;
      case 'admin':
      default:
        return UserRole.admin;
    }
  }
}
