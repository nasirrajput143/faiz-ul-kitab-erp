import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';

abstract class ResultsRemoteDataSource {
  Future<List<ExamResultModel>> getResultsForStudent(String rollNumber);
  Future<List<ExamResultModel>> getResultsForDepartment(String department);
  Future<List<ExamResultModel>> getAllResults();
  Future<void> submitExamResult(ExamResultModel result);
}

class ResultsRemoteDataSourceImpl implements ResultsRemoteDataSource {
  final SupabaseClientService? supabaseService;

  final List<ExamResultModel> _localMockResults = [
    ExamResultModel(
      id: 'res-1',
      studentId: 'std_rem_1',
      studentName: 'Muhammad Ali',
      rollNumber: 'FK-2026-001',
      examTitle: 'Mid-Term Examination 2026',
      department: 'Hifz-ul-Quran (Class 5A)',
      subject: 'Tajweed & Makharij',
      totalMarks: 100,
      obtainedMarks: 94,
      percentage: 94.0,
      grade: 'A+',
      teacherRemarks: 'Excellent pronunciation and fluency.',
      examDate: DateTime(2026, 6, 15),
    ),
    ExamResultModel(
      id: 'res-2',
      studentId: 'std_rem_1',
      studentName: 'Muhammad Ali',
      rollNumber: 'FK-2026-001',
      examTitle: 'Mid-Term Examination 2026',
      department: 'Hifz-ul-Quran (Class 5A)',
      subject: 'Hifz Memorization Test',
      totalMarks: 100,
      obtainedMarks: 98,
      percentage: 98.0,
      grade: 'A+',
      teacherRemarks: 'Flawless recall with zero mistakes.',
      examDate: DateTime(2026, 6, 16),
    ),
    ExamResultModel(
      id: 'res-3',
      studentId: 'std_rem_2',
      studentName: 'Usman Ghani',
      rollNumber: 'FK-2026-002',
      examTitle: 'Mid-Term Examination 2026',
      department: 'Dars-e-Nizami (Class 6B)',
      subject: 'Arabic Grammar',
      totalMarks: 100,
      obtainedMarks: 85,
      percentage: 85.0,
      grade: 'A',
      teacherRemarks: 'Good grasp of Nahw and Sarf.',
      examDate: DateTime(2026, 6, 15),
    ),
  ];

  ResultsRemoteDataSourceImpl({this.supabaseService});

  @override
  Future<List<ExamResultModel>> getResultsForStudent(String rollNumber) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final data = await supabaseService!.client
            .from('exam_results')
            .select()
            .eq('roll_number', rollNumber)
            .order('exam_date', ascending: false);

        final list = (data as List).map((json) => ExamResultModel.fromJson(json)).toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }

    return _localMockResults.where((r) => r.rollNumber == rollNumber).toList();
  }

  @override
  Future<List<ExamResultModel>> getResultsForDepartment(String department) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final data = await supabaseService!.client
            .from('exam_results')
            .select()
            .ilike('department', '%$department%')
            .order('exam_date', ascending: false);

        final list = (data as List).map((json) => ExamResultModel.fromJson(json)).toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }

    return _localMockResults.where((r) => r.department.toLowerCase().contains(department.toLowerCase())).toList();
  }

  @override
  Future<List<ExamResultModel>> getAllResults() async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final data = await supabaseService!.client
            .from('exam_results')
            .select()
            .order('exam_date', ascending: false);

        final list = (data as List).map((json) => ExamResultModel.fromJson(json)).toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }

    return List.from(_localMockResults);
  }

  @override
  Future<void> submitExamResult(ExamResultModel result) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        await supabaseService!.client.from('exam_results').insert(result.toJson());
        return;
      } catch (_) {}
    }

    _localMockResults.add(result);
  }
}
