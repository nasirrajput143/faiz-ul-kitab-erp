import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/notices/data/models/notice_model.dart';

abstract class NoticesRemoteDataSource {
  Future<List<NoticeModel>> getNoticesForRole(
      {required String role, String? department});
  Future<List<NoticeModel>> getAllNotices();
  Future<void> createNotice(NoticeModel notice);
  Future<void> deleteNotice(String id);
}

/// Notices backed by the real Supabase `notices` table
/// (created by supabase/phase1_missing_tables.sql). See the diary
/// datasource for the Phase 1 wiring note.
class NoticesRemoteDataSourceImpl implements NoticesRemoteDataSource {
  final SupabaseClientService? supabaseService;

  NoticesRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  List<NoticeModel> _mapList(dynamic data) {
    return (data as List)
        .map((item) =>
            NoticeModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<List<NoticeModel>> getNoticesForRole(
      {required String role, String? department}) async {
    final data = await _client
        .from('notices')
        .select()
        .order('created_at', ascending: false);
    return _filterNotices(_mapList(data), role, department);
  }

  List<NoticeModel> _filterNotices(
      List<NoticeModel> list, String role, String? department) {
    return list.where((n) {
      if (role == 'admin' || role == 'principal') return true;

      final aud = n.targetAudience.toLowerCase();
      if (aud == 'all') return true;

      if (role == 'student' && (aud == 'students' || aud == 'student')) {
        if (n.targetDepartment != null && department != null) {
          return n.targetDepartment!
                  .toLowerCase()
                  .contains(department.toLowerCase()) ||
              department
                  .toLowerCase()
                  .contains(n.targetDepartment!.toLowerCase());
        }
        return true;
      }

      if (role == 'teacher' && (aud == 'teachers' || aud == 'teacher')) {
        if (n.targetDepartment != null && department != null) {
          return n.targetDepartment!
                  .toLowerCase()
                  .contains(department.toLowerCase()) ||
              department
                  .toLowerCase()
                  .contains(n.targetDepartment!.toLowerCase());
        }
        return true;
      }

      if (role == 'parent' && (aud == 'parents' || aud == 'parent')) {
        return true;
      }
      if (role == 'accountant' && (aud == 'accountant' || aud == 'finance')) {
        return true;
      }

      return false;
    }).toList();
  }

  @override
  Future<List<NoticeModel>> getAllNotices() async {
    final data = await _client
        .from('notices')
        .select()
        .order('created_at', ascending: false);
    return _mapList(data);
  }

  @override
  Future<void> createNotice(NoticeModel notice) async {
    await _client.from('notices').insert(notice.toSupabaseJson());
  }

  @override
  Future<void> deleteNotice(String id) async {
    if (!isUuidValue(id)) {
      throw ArgumentError('Cannot delete a notice without a valid id.');
    }
    // .select() so an RLS-denied delete (0 rows, no PostgREST error)
    // surfaces as a failure instead of looking successful.
    final deleted =
        await _client.from('notices').delete().eq('id', id).select('id');
    if ((deleted as List).isEmpty) {
      throw StateError(
          'Notice was not deleted. You may not have permission to delete it.');
    }
  }
}
