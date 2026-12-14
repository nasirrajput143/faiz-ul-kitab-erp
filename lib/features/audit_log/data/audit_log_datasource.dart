import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/audit/audit_setup.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';

/// One row of `public.audit_logs` as shown in the viewer.
class AuditLogEntry {
  final String id;
  final String? actorId;
  final String? actorEmail;
  final String? actorRole;
  final String action;
  final String entity;
  final String? entityId;
  final String? summary;
  final DateTime? createdAt;

  const AuditLogEntry({
    required this.id,
    this.actorId,
    this.actorEmail,
    this.actorRole,
    required this.action,
    required this.entity,
    this.entityId,
    this.summary,
    this.createdAt,
  });

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) => AuditLogEntry(
        id: json['id']?.toString() ?? '',
        actorId: json['actor_id']?.toString(),
        actorEmail: json['actor_email']?.toString(),
        actorRole: json['actor_role']?.toString(),
        action: json['action']?.toString() ?? '',
        entity: json['entity']?.toString() ?? '',
        entityId: json['entity_id']?.toString(),
        summary: json['summary']?.toString(),
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      );
}

/// Read side of the Phase 7c audit log (admin/principal only — RLS
/// enforces it; the page also hides itself from other roles).
///
/// Server-side filtering + range pagination, newest first. Before the
/// Phase 7 SQL runs, [fetchPage] throws [Phase7AuditSetupException]
/// so the page shows the Urdu setup message instead of an error.
class AuditLogDataSource {
  final SupabaseClientService? supabaseService;

  AuditLogDataSource({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  static const int pageSize = 30;

  /// Fetches one page. [action] null = all actions; [search] matches
  /// summary / actor email / entity (case-insensitive contains);
  /// [since] null = all time. [offset] is the row offset for
  /// load-more pagination.
  Future<List<AuditLogEntry>> fetchPage({
    String? action,
    String? search,
    DateTime? since,
    int offset = 0,
    int limit = pageSize,
  }) async {
    try {
      var query = _client.from('audit_logs').select();
      if (action != null && action.isNotEmpty) {
        query = query.eq('action', action);
      }
      if (since != null) {
        query = query.gte('created_at', since.toUtc().toIso8601String());
      }
      final term = _sanitizeSearch(search);
      if (term.isNotEmpty) {
        query = query.or(
          'summary.ilike.%$term%,'
          'actor_email.ilike.%$term%,'
          'entity.ilike.%$term%',
        );
      }
      final data = await query
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);
      return (data as List)
          .map((row) =>
              AuditLogEntry.fromJson(Map<String, dynamic>.from(row as Map)))
          .toList();
    } catch (e) {
      if (isPhase7AuditSetupMissing(e)) {
        throw const Phase7AuditSetupException();
      }
      rethrow;
    }
  }

  /// PostgREST `or=(...)` syntax breaks on commas/parentheses and
  /// ilike treats %/_ as wildcards; strip them from user input.
  static String _sanitizeSearch(String? search) {
    if (search == null) return '';
    return search.replaceAll(RegExp(r'[%_,()*\\]'), ' ').trim();
  }
}
