import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/account_management/data/datasources/account_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

/// Phase 2 account management: with Supabase uninitialized (the test
/// environment never calls Supabase.initialize), the datasource must fail
/// loudly with a StateError instead of serving demo data or attempting a
/// network sign-up. Constructing it must not touch Supabase.instance.
void main() {
  bool isNotInitialized(Object e) =>
      e is StateError && e.toString().contains('Supabase is not initialized');

  group('AccountRemoteDataSourceImpl without Supabase initialized', () {
    test('constructor does not throw', () {
      expect(() => AccountRemoteDataSourceImpl(), returnsNormally);
    });

    test('listProfiles throws StateError', () {
      final ds = AccountRemoteDataSourceImpl();
      expect(() => ds.listProfiles(), throwsA(predicate(isNotInitialized)));
    });

    test('listLinkableStudents throws StateError', () {
      final ds = AccountRemoteDataSourceImpl();
      expect(() => ds.listLinkableStudents(),
          throwsA(predicate(isNotInitialized)));
    });

    test('listLinkableTeachers throws StateError', () {
      final ds = AccountRemoteDataSourceImpl();
      expect(() => ds.listLinkableTeachers(),
          throwsA(predicate(isNotInitialized)));
    });

    test('createAccount throws StateError before any sign-up attempt', () {
      final ds = AccountRemoteDataSourceImpl();
      expect(
        () => ds.createAccount(
          fullName: 'Qari Tariq Ali',
          email: 'teacher@example.com',
          password: 'secret123',
          role: UserRole.teacher,
        ),
        throwsA(predicate(isNotInitialized)),
      );
    });
  });
}
