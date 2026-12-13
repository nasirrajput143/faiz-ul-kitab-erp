import 'package:faiz_ul_kitab/features/account_management/data/datasources/account_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/entities/account_management.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/entities/parent_link.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/repositories/account_repository.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

/// Thin passthrough: the remote datasource is the only source of truth
/// and its errors propagate to the UI (Phase 1 rule, no demo fallback).
class AccountRepositoryImpl implements AccountRepository {
  final AccountRemoteDataSource remoteDataSource;

  AccountRepositoryImpl({required this.remoteDataSource});

  @override
  Future<CreatedAccount> createAccount({
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? linkStudentId,
    String? linkTeacherId,
    List<String> linkStudentIds = const [],
  }) {
    return remoteDataSource.createAccount(
      fullName: fullName,
      email: email,
      password: password,
      role: role,
      linkStudentId: linkStudentId,
      linkTeacherId: linkTeacherId,
      linkStudentIds: linkStudentIds,
    );
  }

  @override
  Future<List<AccountProfile>> listProfiles() =>
      remoteDataSource.listProfiles();

  @override
  Future<List<LinkableStudent>> listLinkableStudents() =>
      remoteDataSource.listLinkableStudents();

  @override
  Future<List<LinkableTeacher>> listLinkableTeachers() =>
      remoteDataSource.listLinkableTeachers();

  @override
  Future<List<ParentLink>> listParentLinks() =>
      remoteDataSource.listParentLinks();

  @override
  Future<int> addParentLinks({
    required String parentUserId,
    required List<String> studentIds,
  }) =>
      remoteDataSource.addParentLinks(
          parentUserId: parentUserId, studentIds: studentIds);

  @override
  Future<void> removeParentLink({
    required String parentUserId,
    required String studentId,
  }) =>
      remoteDataSource.removeParentLink(
          parentUserId: parentUserId, studentId: studentId);

  @override
  Future<void> clearLegacyParentLink({
    required String parentUserId,
    required String studentId,
  }) =>
      remoteDataSource.clearLegacyParentLink(
          parentUserId: parentUserId, studentId: studentId);
}
