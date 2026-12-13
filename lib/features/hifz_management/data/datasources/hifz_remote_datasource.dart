import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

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
    try {
      await _save(record.toSupabaseJson(), record.id);
    } catch (e) {
      if (!isTeacherRemarksColumnMissing(e)) rethrow;
      // Phase 3 SQL not run yet: the teacher_remarks column does not
      // exist. Retry once without remarks so the record itself still
      // saves, then surface a notice if remarks were actually dropped.
      final withoutRemarks = record.toSupabaseJson()..remove('teacher_remarks');
      await _save(withoutRemarks, record.id);
      if (record.teacherRemarks.trim().isNotEmpty) {
        throw const HifzRemarksNotSavedException();
      }
    }
  }

  Future<void> _save(Map<String, dynamic> payload, String recordId) async {
    if (isUuidValue(recordId)) {
      // Editing an existing saved record updates that row in place.
      await _client.from('hifz_records').update(payload).eq('id', recordId);
    } else {
      // A new daily record is always a new row so history is preserved;
      // never upsert/overwrite by student.
      await _client.from('hifz_records').insert(payload);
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

/// True when [error] means the `hifz_records.teacher_remarks` column
/// does not exist yet (Phase 3 SQL not run). Postgres reports an
/// unknown column as SQLSTATE 42703; PostgREST reports a column missing
/// from its schema cache as PGRST204. The message fallback requires
/// both the column name and a missing-column phrase so unrelated
/// errors mentioning teacher_remarks are not misclassified.
bool isTeacherRemarksColumnMissing(Object? error) {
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
  if (code == '42703' || code == 'PGRST204') return true;
  final lower = text.toString().toLowerCase();
  if (lower.contains('42703') || lower.contains('pgrst204')) return true;
  if (!lower.contains('teacher_remarks')) return false;
  return lower.contains('does not exist') ||
      lower.contains('schema cache') ||
      lower.contains('could not find') ||
      (lower.contains('column') && lower.contains('not found'));
}
