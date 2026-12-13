import 'package:equatable/equatable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One row of `public.parent_links` (Phase 3): a parent login linked to
/// one child. A parent may have many rows (siblings), and a child may
/// appear under more than one parent login. This replaces the old
/// single-slot `students.user_id` link for parents; that column remains
/// the student's own login link and a legacy fallback for parents who
/// were linked before Phase 3.
///
/// [studentName]/[rollNumber] are display fields filled in from the
/// students table when listing; they are not columns of parent_links.
class ParentLink extends Equatable {
  final String id;
  final String parentUserId;
  final String studentId;
  final String? relation;
  final String studentName;
  final String rollNumber;

  const ParentLink({
    required this.id,
    required this.parentUserId,
    required this.studentId,
    this.relation,
    this.studentName = '',
    this.rollNumber = '',
  });

  @override
  List<Object?> get props =>
      [id, parentUserId, studentId, relation, studentName, rollNumber];
}

/// Message shown whenever parent multi-child linking is attempted before
/// the Phase 3 SQL has been run in the Supabase dashboard.
const String parentLinksMissingMessage =
    'Parent multi-child linking is not set up in the database yet. '
    'Run supabase/phase3_parent_links.sql in the Supabase SQL Editor '
    'first, then try again.';

/// Pure payload builder for inserting parent_links rows: trims ids,
/// drops blanks and duplicates, preserves selection order. [relation]
/// is included only when non-blank.
List<Map<String, dynamic>> buildParentLinkPayloads({
  required String parentUserId,
  required Iterable<String> studentIds,
  String? relation,
}) {
  final seen = <String>{};
  final payloads = <Map<String, dynamic>>[];
  final trimmedRelation = relation?.trim();
  for (final rawId in studentIds) {
    final studentId = rawId.trim();
    if (studentId.isEmpty || !seen.add(studentId)) continue;
    payloads.add({
      'parent_user_id': parentUserId.trim(),
      'student_id': studentId,
      if (trimmedRelation != null && trimmedRelation.isNotEmpty)
        'relation': trimmedRelation,
    });
  }
  return payloads;
}

/// True when [error] means the `parent_links` table does not exist yet
/// (Phase 3 SQL not run), as opposed to a real failure such as an RLS
/// denial. Postgres reports a missing table as SQLSTATE 42P01;
/// PostgREST reports a table missing from its schema cache as PGRST205
/// ("Could not find the table 'public.parent_links' in the schema
/// cache"). The message fallback requires both the table name and a
/// missing-table phrase so an unrelated error that merely mentions
/// parent_links is not misclassified.
bool isParentLinksTableMissing(Object? error) {
  if (error == null) return false;
  String? code;
  final text = StringBuffer(error.toString());
  if (error is PostgrestException) {
    code = error.code;
    text
      ..write(' ${error.message}')
      ..write(' ${error.details ?? ''}')
      ..write(' ${error.hint ?? ''}');
  }
  if (code == '42P01' || code == 'PGRST205') return true;
  final lower = text.toString().toLowerCase();
  if (lower.contains('42p01') || lower.contains('pgrst205')) return true;
  if (!lower.contains('parent_links')) return false;
  return lower.contains('does not exist') ||
      lower.contains('schema cache') ||
      lower.contains('could not find the table') ||
      lower.contains('relation') && lower.contains('not found');
}

/// Pure child-resolution rule for the parent portal (Phase 3):
/// children linked via parent_links win; when there are no links — or
/// the parent_links table does not exist yet — fall back to the legacy
/// `students.user_id` link so parents created before Phase 3 keep
/// seeing their child. Order is preserved, blanks/duplicates dropped.
List<String> resolveParentChildIds({
  required List<String> linkedStudentIds,
  required List<String> legacyStudentIds,
  required bool parentLinksTableMissing,
}) {
  List<String> clean(List<String> ids) {
    final seen = <String>{};
    return [
      for (final raw in ids)
        if (raw.trim().isNotEmpty && seen.add(raw.trim())) raw.trim(),
    ];
  }

  final linked = clean(linkedStudentIds);
  if (!parentLinksTableMissing && linked.isNotEmpty) return linked;
  return clean(legacyStudentIds);
}
