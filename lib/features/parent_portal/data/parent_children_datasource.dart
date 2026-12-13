import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/entities/parent_link.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

abstract class ParentChildrenDataSource {
  /// Children of the signed-in parent [parentUserId], in link order.
  Future<List<StudentModel>> getChildrenForParent(String parentUserId);
}

/// Phase 3 parent-portal child resolution.
///
/// Primary source: `parent_links` rows for this parent (a parent can be
/// linked to many children/siblings), joined to `students` by id.
/// Fallback: the legacy single link `students.user_id = parent`, used
/// when the parent has no parent_links rows yet or the parent_links
/// table does not exist (Phase 3 SQL not run) — parents created before
/// Phase 3 keep seeing their child either way. The rule itself is the
/// pure [resolveParentChildIds] helper.
///
/// Row Level Security does the real enforcement: the Phase 3 policies
/// only return students/fee/attendance/results/hifz/diary rows for
/// children linked to the caller, so this query can never surface
/// another family's child even if ids were guessed.
class ParentChildrenDataSourceImpl implements ParentChildrenDataSource {
  final SupabaseClientService? supabaseService;

  ParentChildrenDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  @override
  Future<List<StudentModel>> getChildrenForParent(String parentUserId) async {
    final parentId = parentUserId.trim();
    if (!isUuidValue(parentId)) return const [];

    var linkedIds = <String>[];
    var tableMissing = false;
    try {
      final rows = await _client
          .from('parent_links')
          .select('student_id, created_at')
          .eq('parent_user_id', parentId)
          .order('created_at');
      linkedIds = (rows as List)
          .map((item) => (item as Map)['student_id']?.toString() ?? '')
          .toList();
    } catch (e) {
      if (!isParentLinksTableMissing(e)) rethrow;
      tableMissing = true;
    }

    // Legacy lookup is only needed when links cannot answer.
    var legacyIds = <String>[];
    if (tableMissing || linkedIds.where((id) => id.isNotEmpty).isEmpty) {
      final rows =
          await _client.from('students').select('id').eq('user_id', parentId);
      legacyIds = (rows as List)
          .map((item) => (item as Map)['id']?.toString() ?? '')
          .toList();
    }

    final childIds = resolveParentChildIds(
      linkedStudentIds: linkedIds,
      legacyStudentIds: legacyIds,
      parentLinksTableMissing: tableMissing,
    );
    if (childIds.isEmpty) return const [];

    final rows =
        await _client.from('students').select().inFilter('id', childIds);
    final byId = <String, StudentModel>{
      for (final item in rows as List)
        (item as Map)['id'].toString():
            StudentModel.fromJson(Map<String, dynamic>.from(item)),
    };
    // Preserve link order (eldest linked first), skip ids RLS hid.
    return [
      for (final id in childIds)
        if (byId[id] != null) byId[id]!,
    ];
  }
}
