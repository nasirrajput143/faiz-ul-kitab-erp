import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';

abstract class TimetableRemoteDataSource {
  Future<List<TimetableModel>> getTimetableForDepartment(String department);
  Future<List<TimetableModel>> getTimetableForTeacher(String teacherName);
  Future<List<TimetableModel>> getAllTimetableEntries();
  Future<void> addTimetableEntry(TimetableModel entry);
  Future<void> deleteTimetableEntry(String id);
}

/// Timetable backed by the real Supabase `timetable_entries` table
/// (created by supabase/phase1_missing_tables.sql).
///
/// Phase 1 also fixed a crash: the old in-memory mock list was declared
/// `const`, so addTimetableEntry threw when it tried to add to it.
class TimetableRemoteDataSourceImpl implements TimetableRemoteDataSource {
  final SupabaseClientService? supabaseService;

  TimetableRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  List<TimetableModel> _mapList(dynamic data) {
    return (data as List)
        .map((item) =>
            TimetableModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<List<TimetableModel>> getTimetableForDepartment(
      String department) async {
    final data = await _client
        .from('timetable_entries')
        .select()
        .ilike('department', '%$department%');
    return _mapList(data);
  }

  @override
  Future<List<TimetableModel>> getTimetableForTeacher(
      String teacherName) async {
    final data = await _client
        .from('timetable_entries')
        .select()
        .ilike('teacher_name', '%$teacherName%');
    return _mapList(data);
  }

  @override
  Future<List<TimetableModel>> getAllTimetableEntries() async {
    final data = await _client.from('timetable_entries').select();
    return _mapList(data);
  }

  @override
  Future<void> addTimetableEntry(TimetableModel entry) async {
    await _client.from('timetable_entries').insert(entry.toSupabaseJson());
  }

  @override
  Future<void> deleteTimetableEntry(String id) async {
    if (!isUuidValue(id)) {
      throw ArgumentError(
          'Cannot delete a timetable entry without a valid id.');
    }
    // .select() so an RLS-denied delete (0 rows, no PostgREST error)
    // surfaces as a failure instead of looking successful.
    final deleted = await _client
        .from('timetable_entries')
        .delete()
        .eq('id', id)
        .select('id');
    if ((deleted as List).isEmpty) {
      throw StateError(
          'Timetable entry was not deleted. You may not have permission to delete it.');
    }
  }
}
