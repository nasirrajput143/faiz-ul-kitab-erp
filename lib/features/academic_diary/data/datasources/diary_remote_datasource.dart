import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';

abstract class DiaryRemoteDataSource {
  Future<List<StudentDiaryModel>> getDiaryForStudent(String rollNumber);
  Future<List<StudentDiaryModel>> getDiaryForDepartment(String department);
  Future<void> submitDiaryEntry(StudentDiaryModel entry);
  Future<void> deleteDiaryEntry(String id);
}

/// Diary backed by the real Supabase `student_diaries` table
/// (created by supabase/phase1_missing_tables.sql).
///
/// Phase 1 wired this to the global Supabase client — previously the
/// service was never injected, so it always served in-memory demo entries
/// and saved entries vanished on restart.
class DiaryRemoteDataSourceImpl implements DiaryRemoteDataSource {
  final SupabaseClientService? supabaseService;

  DiaryRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  List<StudentDiaryModel> _mapList(dynamic data) {
    return (data as List)
        .map((item) =>
            StudentDiaryModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<List<StudentDiaryModel>> getDiaryForStudent(String rollNumber) async {
    final data = await _client
        .from('student_diaries')
        .select()
        .eq('roll_number', rollNumber)
        .order('date', ascending: false);
    return _mapList(data);
  }

  @override
  Future<List<StudentDiaryModel>> getDiaryForDepartment(
      String department) async {
    final data = await _client
        .from('student_diaries')
        .select()
        .ilike('department', '%$department%')
        .order('date', ascending: false);
    return _mapList(data);
  }

  @override
  Future<void> submitDiaryEntry(StudentDiaryModel entry) async {
    await _client.from('student_diaries').insert(entry.toSupabaseJson());
  }

  @override
  Future<void> deleteDiaryEntry(String id) async {
    if (!isUuidValue(id)) {
      throw ArgumentError('Cannot delete a diary entry without a valid id.');
    }
    // .select() so an RLS-denied delete (0 rows, no PostgREST error)
    // surfaces as a failure instead of looking successful.
    final deleted = await _client
        .from('student_diaries')
        .delete()
        .eq('id', id)
        .select('id');
    if ((deleted as List).isEmpty) {
      throw StateError(
          'Diary entry was not deleted. You may not have permission to delete it.');
    }
  }
}
