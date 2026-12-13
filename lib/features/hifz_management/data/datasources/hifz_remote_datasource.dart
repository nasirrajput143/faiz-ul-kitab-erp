import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';

abstract class HifzRemoteDataSource {
  Future<List<HifzRecordModel>> getHifzRecords();
  Future<List<HifzRecordModel>> getHifzRecordsForStudent(String studentId);
  Future<void> saveHifzRecord(HifzRecordModel record);
  Future<void> deleteHifzRecord(String recordId);
}

/// Hifz records backed by the real Supabase `hifz_records` table.
///
/// Phase 2 removed the hardcoded demo records that were silently shown
/// whenever the query failed or the table was empty. Errors now propagate
/// to the UI and an empty table shows an empty state.
class HifzRemoteDataSourceImpl implements HifzRemoteDataSource {
  final SupabaseClientService? supabaseService;

  HifzRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  @override
  Future<List<HifzRecordModel>> getHifzRecords() async {
    final data = await _client
        .from('hifz_records')
        .select()
        .order('record_date', ascending: false);
    return (data as List<dynamic>)
        .map((item) =>
            HifzRecordModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<List<HifzRecordModel>> getHifzRecordsForStudent(
      String studentId) async {
    final query = _client.from('hifz_records').select();
    final data = isUuidValue(studentId)
        ? await query
            .eq('student_id', studentId)
            .order('record_date', ascending: false)
        : await query
            .eq('roll_number', studentId)
            .order('record_date', ascending: false);
    return (data as List<dynamic>)
        .map((item) =>
            HifzRecordModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<void> saveHifzRecord(HifzRecordModel record) async {
    if (isUuidValue(record.id)) {
      // Editing an existing saved record updates that row in place.
      await _client
          .from('hifz_records')
          .update(record.toSupabaseJson())
          .eq('id', record.id);
    } else {
      // A new daily record is always a new row so history is preserved;
      // never upsert/overwrite by student.
      await _client.from('hifz_records').insert(record.toSupabaseJson());
    }
  }

  @override
  Future<void> deleteHifzRecord(String recordId) async {
    if (!isUuidValue(recordId)) {
      throw Exception('This record has no saved record to delete.');
    }
    await _client.from('hifz_records').delete().eq('id', recordId);
  }
}
