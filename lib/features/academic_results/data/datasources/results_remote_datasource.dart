import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';

abstract class ResultsRemoteDataSource {
  Future<List<ExamResultModel>> getResultsForStudent(String rollNumber);
  Future<List<ExamResultModel>> getResultsForDepartment(String department);
  Future<List<ExamResultModel>> getAllResults();
  Future<void> submitExamResult(ExamResultModel result);
  Future<void> deleteResult(String id);
}

/// Exam results backed by the real Supabase `exam_results` table
/// (created by supabase/phase1_missing_tables.sql). See the diary
/// datasource for the Phase 1 wiring note.
class ResultsRemoteDataSourceImpl implements ResultsRemoteDataSource {
  final SupabaseClientService? supabaseService;

  ResultsRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  List<ExamResultModel> _mapList(dynamic data) {
    return (data as List)
        .map((item) =>
            ExamResultModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<List<ExamResultModel>> getResultsForStudent(String rollNumber) async {
    final data = await _client
        .from('exam_results')
        .select()
        .eq('roll_number', rollNumber)
        .order('exam_date', ascending: false);
    return _mapList(data);
  }

  @override
  Future<List<ExamResultModel>> getResultsForDepartment(
      String department) async {
    final data = await _client
        .from('exam_results')
        .select()
        .ilike('department', '%$department%')
        .order('exam_date', ascending: false);
    return _mapList(data);
  }

  @override
  Future<List<ExamResultModel>> getAllResults() async {
    final data = await _client
        .from('exam_results')
        .select()
        .order('exam_date', ascending: false);
    return _mapList(data);
  }

  @override
  Future<void> submitExamResult(ExamResultModel result) async {
    await _client.from('exam_results').insert(result.toSupabaseJson());
  }

  @override
  Future<void> deleteResult(String id) async {
    if (!isUuidValue(id)) {
      throw ArgumentError('Cannot delete a result without a valid id.');
    }
    // .select() so an RLS-denied delete (0 rows, no PostgREST error)
    // surfaces as a failure instead of looking successful.
    final deleted =
        await _client.from('exam_results').delete().eq('id', id).select('id');
    if ((deleted as List).isEmpty) {
      throw StateError(
          'Result was not deleted. You may not have permission to delete it.');
    }
  }
}
