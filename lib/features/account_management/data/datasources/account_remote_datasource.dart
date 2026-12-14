import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/config/app_config.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/entities/account_management.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/entities/parent_link.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

abstract class AccountRemoteDataSource {
  /// Creates a Supabase Auth login, its `public.profiles` row, and
  /// optionally links it to a student record ([linkStudentId], student
  /// logins), a teacher record ([linkTeacherId]), or — Phase 3, parent
  /// logins only — many children via parent_links ([linkStudentIds]).
  /// For a parent, a lone [linkStudentId] is treated as a one-child
  /// [linkStudentIds] for backwards compatibility.
  Future<CreatedAccount> createAccount({
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
    String? linkStudentId,
    String? linkTeacherId,
    List<String> linkStudentIds = const [],
  });

  Future<List<AccountProfile>> listProfiles();
  Future<List<LinkableStudent>> listLinkableStudents();
  Future<List<LinkableTeacher>> listLinkableTeachers();

  /// All parent_links rows with child display names filled in.
  /// Throws [AccountManagementException] with
  /// `isParentLinksTableMissing` when the Phase 3 SQL has not run yet.
  Future<List<ParentLink>> listParentLinks();

  /// Links [studentIds] to an existing parent login (duplicates are
  /// ignored). Returns how many children were requested.
  Future<int> addParentLinks({
    required String parentUserId,
    required List<String> studentIds,
  });

  /// Removes one parent_links row (unlink one child).
  Future<void> removeParentLink({
    required String parentUserId,
    required String studentId,
  });

  /// Clears a legacy pre-Phase-3 link (`students.user_id` = parent),
  /// only when that student row is still linked to this parent.
  Future<void> clearLegacyParentLink({
    required String parentUserId,
    required String studentId,
  });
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
///  * Phase 3: parents link to children through `parent_links` rows
///    (many children per parent), so creating a parent no longer
///    overwrites `students.user_id` — that slot is the student's own
///    login link. Parents created before Phase 3 may still be linked
///    through `students.user_id`; the parent portal falls back to it
///    and this screen can clear it (clearLegacyParentLink).
///  * If children are selected for a new parent but the parent_links
///    table does not exist yet, creation is refused BEFORE the auth
///    user is created, with a message naming the SQL file to run — no
///    half-created account is left behind in that case.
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
    List<String> linkStudentIds = const [],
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
    // Phase 3: normalise the parent child selection. A parent may pick
    // many children; a lone linkStudentId counts as a one-child pick.
    final childIds = <String>[];
    if (role == UserRole.parent) {
      final seen = <String>{};
      for (final id in [
        ...linkStudentIds,
        if (linkStudentId != null) linkStudentId,
      ]) {
        final trimmed = id.trim();
        if (trimmed.isNotEmpty && seen.add(trimmed)) childIds.add(trimmed);
      }
    } else if (linkStudentIds.isNotEmpty) {
      throw const AccountManagementException(
          'Only a parent account can be linked to multiple children.');
    }
    for (final linkId in [
      if (role != UserRole.parent) linkStudentId,
      linkTeacherId,
      ...childIds,
    ]) {
      if (linkId != null && !isUuidValue(linkId)) {
        throw const AccountManagementException(
            'The selected record has no valid database id and cannot be linked.');
      }
    }
    if (childIds.isNotEmpty && linkTeacherId != null) {
      throw const AccountManagementException(
          'Link the account to either children or a teacher record, not both.');
    }

    // Pre-SQL guard: if children were selected, make sure parent_links
    // exists BEFORE creating the auth user, so a missing Phase 3 SQL
    // run cannot leave a half-created parent account behind.
    if (childIds.isNotEmpty) {
      await _ensureParentLinksTable(mainClient);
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

    // Parents link via parent_links below; students.user_id is only
    // written for a student login, never for a parent (Phase 3), so a
    // child's own login link is no longer replaced by a parent's.
    final linkTable = (role != UserRole.parent && linkStudentId != null)
        ? 'students'
        : linkTeacherId != null
            ? 'teachers'
            : null;
    final linkId =
        (role != UserRole.parent ? linkStudentId : null) ?? linkTeacherId;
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

    if (childIds.isNotEmpty) {
      try {
        await _insertParentLinks(mainClient,
            parentUserId: user.id, studentIds: childIds);
      } catch (e) {
        throw AccountManagementException(
            'The login and profile were created (user id ${user.id}) but '
            'linking the selected children failed, so the parent cannot '
            'see them yet. Add the links from User Accounts once fixed. '
            'Error: $e',
            isParentLinksTableMissing: isParentLinksTableMissing(e));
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

    // Phase 7c audit (fire-and-forget, silent pre-SQL). Actor is the
    // admin on the main client; the new account is the entity.
    AuditLogger.log(
      AuditActions.accountCreated,
      'account',
      entityId: user.id,
      summary: 'Created ${role.name} account for $name ($normalizedEmail)'
          '${childIds.isEmpty ? '' : ', linked to ${childIds.length} '
              'child(ren)'}',
    );
    return CreatedAccount(
      userId: user.id,
      confirmationPending: confirmationPending,
      linkedChildrenCount: childIds.length,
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

  /// Throws a clear setup error when parent_links does not exist yet.
  /// A one-row probe: RLS lets admin/principal/teacher/accountant and
  /// the owning parent select, and this screen runs as admin.
  Future<void> _ensureParentLinksTable(SupabaseClient client) async {
    try {
      await client.from('parent_links').select('id').limit(1);
    } catch (e) {
      if (isParentLinksTableMissing(e)) {
        throw const AccountManagementException(parentLinksMissingMessage,
            isParentLinksTableMissing: true);
      }
      rethrow;
    }
  }

  Future<void> _insertParentLinks(
    SupabaseClient client, {
    required String parentUserId,
    required List<String> studentIds,
  }) async {
    final payloads = buildParentLinkPayloads(
        parentUserId: parentUserId, studentIds: studentIds);
    if (payloads.isEmpty) return;
    // Upsert-ignore so re-adding an already linked child is a no-op
    // instead of a unique-violation error.
    await client.from('parent_links').upsert(
          payloads,
          onConflict: 'parent_user_id,student_id',
          ignoreDuplicates: true,
        );
  }

  @override
  Future<List<ParentLink>> listParentLinks() async {
    final client = _client;
    final List<dynamic> rows;
    try {
      rows = await client
          .from('parent_links')
          .select('id, parent_user_id, student_id, relation, created_at')
          .order('created_at');
    } catch (e) {
      if (isParentLinksTableMissing(e)) {
        throw const AccountManagementException(parentLinksMissingMessage,
            isParentLinksTableMissing: true);
      }
      rethrow;
    }
    final links = rows.map((item) {
      final row = Map<String, dynamic>.from(item as Map);
      return ParentLink(
        id: row['id']?.toString() ?? '',
        parentUserId: row['parent_user_id']?.toString() ?? '',
        studentId: row['student_id']?.toString() ?? '',
        relation: row['relation']?.toString(),
      );
    }).toList();
    if (links.isEmpty) return links;

    // Fill in child display names with one students query (admin can
    // read all students under Phase 1 RLS).
    final studentIds = links.map((l) => l.studentId).toSet().toList();
    final students = await client
        .from('students')
        .select('id, full_name, roll_number')
        .inFilter('id', studentIds);
    final byId = <String, Map<String, dynamic>>{
      for (final item in students as List)
        (item as Map)['id'].toString(): Map<String, dynamic>.from(item),
    };
    return links.map((link) {
      final student = byId[link.studentId];
      return ParentLink(
        id: link.id,
        parentUserId: link.parentUserId,
        studentId: link.studentId,
        relation: link.relation,
        studentName: student?['full_name']?.toString() ?? '(unknown student)',
        rollNumber: student?['roll_number']?.toString() ?? '',
      );
    }).toList();
  }

  @override
  Future<int> addParentLinks({
    required String parentUserId,
    required List<String> studentIds,
  }) async {
    final client = _client;
    if (!isUuidValue(parentUserId) ||
        studentIds.any((id) => !isUuidValue(id.trim()))) {
      throw const AccountManagementException(
          'The selected record has no valid database id and cannot be linked.');
    }
    try {
      await _insertParentLinks(client,
          parentUserId: parentUserId, studentIds: studentIds);
    } catch (e) {
      if (isParentLinksTableMissing(e)) {
        throw const AccountManagementException(parentLinksMissingMessage,
            isParentLinksTableMissing: true);
      }
      rethrow;
    }
    return buildParentLinkPayloads(
            parentUserId: parentUserId, studentIds: studentIds)
        .length;
  }

  @override
  Future<void> removeParentLink({
    required String parentUserId,
    required String studentId,
  }) async {
    try {
      // .select() so an RLS-denied delete (0 rows, no PostgREST error)
      // still surfaces as a failure.
      final deleted = await _client
          .from('parent_links')
          .delete()
          .eq('parent_user_id', parentUserId)
          .eq('student_id', studentId)
          .select('id');
      if ((deleted as List).isEmpty) {
        throw const AccountManagementException(
            'That child link was not removed (it may already be gone, '
            'or your account may not manage parent links).');
      }
    } on AccountManagementException {
      rethrow;
    } catch (e) {
      if (isParentLinksTableMissing(e)) {
        throw const AccountManagementException(parentLinksMissingMessage,
            isParentLinksTableMissing: true);
      }
      rethrow;
    }
  }

  @override
  Future<void> clearLegacyParentLink({
    required String parentUserId,
    required String studentId,
  }) async {
    // Guarded by user_id = parentUserId so this can never clear a
    // student's own login link by mistake.
    final updated = await _client
        .from('students')
        .update({'user_id': null})
        .eq('id', studentId)
        .eq('user_id', parentUserId)
        .select('id');
    if ((updated as List).isEmpty) {
      throw const AccountManagementException(
          'That legacy link was not cleared (the student record is no '
          'longer linked to this parent).');
    }
  }
}
