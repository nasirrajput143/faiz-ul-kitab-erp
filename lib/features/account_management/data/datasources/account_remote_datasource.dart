import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/config/app_config.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/entities/account_management.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

abstract class AccountRemoteDataSource {
  /// Creates a Supabase Auth login, its `public.profiles` row, and
  /// optionally links it to a student record ([linkStudentId], used for
  /// student and parent logins) or a teacher record ([linkTeacherId]).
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

/// Admin account creation without a service-role key.
///
/// Approach (Phase 2, decided): the auth user is created with a SECONDARY
/// [SupabaseClient] built from the public URL + publishable anon key,
/// calling `auth.signUp`. The admin's own session lives in
/// `Supabase.instance` and is never touched, so the admin stays signed in.
/// The profile row and the student/teacher link are then written with the
/// MAIN (admin) client, which the Phase 1 RLS policies allow for admins.
/// The service-role key is never embedded in the app.
///
/// Known limits of this approach:
///  * If email confirmation is enabled in Supabase Auth, `signUp` returns
///    no session; the account exists but the user cannot sign in until
///    they confirm. We still save the profile/link and report
///    [CreatedAccount.confirmationPending].
///  * Sign-up is a public endpoint: this flow cannot set a password
///    without the user, force-confirm an email, disable/delete a login,
///    or list auth users. Those need the Supabase dashboard (or a future
///    server-side function holding the service-role key).
///  * If the profile insert or link update fails after the auth user was
///    created, the login exists without a profile/link. The thrown
///    [AccountManagementException] names the new user id so the row can
///    be repaired manually; retrying with the same email will report
///    "already registered".
///  * `students.user_id` holds ONE linked login, shared by the student
///    and parent roles: linking a parent to a child record replaces any
///    student login link on that record (and vice versa).
class AccountRemoteDataSourceImpl implements AccountRemoteDataSource {
  final SupabaseClientService? supabaseService;

  /// Public project URL / publishable key used for the secondary client.
  /// Injectable for tests; defaults come from [AppConfig].
  final String supabaseUrl;
  final String supabaseAnonKey;

  // The constructor must not touch Supabase.instance: tests construct this
  // with Supabase uninitialized and expect a StateError on first use.
  AccountRemoteDataSourceImpl({
    this.supabaseService,
    this.supabaseUrl = AppConfig.supabaseUrl,
    this.supabaseAnonKey = AppConfig.supabaseAnonKey,
  });

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  @override
  Future<CreatedAccount> createAccount({
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? linkStudentId,
    String? linkTeacherId,
  }) async {
    // Resolve the admin (main) client first: when Supabase is not
    // initialized this throws StateError before any network sign-up.
    final mainClient = _client;

    final name = fullName.trim();
    final normalizedEmail = email.trim().toLowerCase();
    if (name.isEmpty) {
      throw const AccountManagementException('Full name is required.');
    }
    if (!normalizedEmail.contains('@')) {
      throw const AccountManagementException('Enter a valid email address.');
    }
    if (password.length < 6) {
      throw const AccountManagementException(
          'Temporary password must be at least 6 characters.');
    }
    if (linkStudentId != null && linkTeacherId != null) {
      throw const AccountManagementException(
          'Link the account to either a student or a teacher record, not both.');
    }
    for (final linkId in [linkStudentId, linkTeacherId]) {
      if (linkId != null && !isUuidValue(linkId)) {
        throw const AccountManagementException(
            'The selected record has no valid database id and cannot be linked.');
      }
    }

    // Secondary client: auto-refresh off, and its session (if any) is
    // discarded below. The admin session in Supabase.instance is untouched.
    final secondaryClient = SupabaseClient(
      supabaseUrl,
      supabaseAnonKey,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );

    AuthResponse response;
    try {
      response = await secondaryClient.auth.signUp(
        email: normalizedEmail,
        password: password,
        data: {'full_name': name},
      );
    } on AuthException catch (e) {
      throw AccountManagementException(
          'Could not create the login: ${e.message}');
    }

    final user = response.user;
    if (user == null) {
      throw const AccountManagementException(
          'Could not create the login: Supabase returned no user.');
    }
    // With email confirmation enabled, Supabase obfuscates a duplicate
    // sign-up by returning a user with an empty identities list instead
    // of an error. That means the email is already registered.
    final identities = user.identities;
    if (identities != null && identities.isEmpty) {
      throw AccountManagementException(
          'A login with email $normalizedEmail is already registered. '
          'Use a different email, or reset that account\'s password from '
          'the Supabase dashboard.');
    }
    final confirmationPending = response.session == null;

    try {
      await mainClient.from('profiles').insert({
        'id': user.id,
        'full_name': name,
        'email': normalizedEmail,
        'role': role.name,
      });
    } catch (e) {
      throw AccountManagementException(
          'The login was created (user id ${user.id}) but its profile '
          'could not be saved, so the user cannot use the app yet. Add a '
          'profiles row for that id in the Supabase dashboard. Error: $e');
    }

    final linkTable = linkStudentId != null
        ? 'students'
        : linkTeacherId != null
            ? 'teachers'
            : null;
    final linkId = linkStudentId ?? linkTeacherId;
    if (linkTable != null && linkId != null) {
      try {
        // .select() so an RLS-denied update (0 rows, no error from
        // PostgREST) still surfaces as a failure.
        final updated = await mainClient
            .from(linkTable)
            .update({'user_id': user.id})
            .eq('id', linkId)
            .select('id');
        if ((updated as List).isEmpty) {
          throw StateError('no $linkTable row was updated');
        }
      } catch (e) {
        throw AccountManagementException(
            'The login and profile were created (user id ${user.id}) but '
            'linking it to the selected record failed. Set user_id to '
            'that id on the record in the Supabase dashboard. Error: $e');
      }
    }

    // Discard the secondary session locally; never sign out globally,
    // which would revoke the new user's tokens.
    if (response.session != null) {
      try {
        await secondaryClient.auth.signOut(scope: SignOutScope.local);
      } catch (_) {
        // Best effort only; the secondary client is dropped either way.
      }
    }

    return CreatedAccount(
      userId: user.id,
      confirmationPending: confirmationPending,
    );
  }

  @override
  Future<List<AccountProfile>> listProfiles() async {
    final data = await _client
        .from('profiles')
        .select('id, full_name, email, role, created_at')
        .order('created_at', ascending: false);
    return (data as List).map((item) {
      final row = Map<String, dynamic>.from(item as Map);
      return AccountProfile(
        id: row['id']?.toString() ?? '',
        fullName: row['full_name']?.toString() ?? '',
        email: row['email']?.toString() ?? '',
        role: row['role']?.toString() ?? '',
        createdAt: row['created_at'] != null
            ? DateTime.tryParse(row['created_at'].toString())
            : null,
      );
    }).toList();
  }

  @override
  Future<List<LinkableStudent>> listLinkableStudents() async {
    final data = await _client
        .from('students')
        .select('id, full_name, roll_number, user_id')
        .eq('is_active', true)
        .order('full_name');
    return (data as List).map((item) {
      final row = Map<String, dynamic>.from(item as Map);
      return LinkableStudent(
        id: row['id']?.toString() ?? '',
        fullName: row['full_name']?.toString() ?? '',
        rollNumber: row['roll_number']?.toString() ?? '',
        userId: row['user_id']?.toString(),
      );
    }).toList();
  }

  @override
  Future<List<LinkableTeacher>> listLinkableTeachers() async {
    final data = await _client
        .from('teachers')
        .select('id, name, employee_id, status, user_id')
        .order('name');
    return (data as List).map((item) {
      final row = Map<String, dynamic>.from(item as Map);
      return LinkableTeacher(
        id: row['id']?.toString() ?? '',
        name: row['name']?.toString() ?? '',
        employeeId: row['employee_id']?.toString() ?? '',
        status: row['status']?.toString() ?? 'Active',
        userId: row['user_id']?.toString(),
      );
    }).toList();
  }
}
