import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';

abstract class DiaryRemoteDataSource {
  Future<List<StudentDiaryModel>> getDiaryForStudent(String rollNumber);
  Future<List<StudentDiaryModel>> getDiaryForDepartment(String department);
  Future<void> submitDiaryEntry(StudentDiaryModel entry);
}

class DiaryRemoteDataSourceImpl implements DiaryRemoteDataSource {
  final SupabaseClientService? supabaseService;

  final List<StudentDiaryModel> _localMockDiaries = [
    StudentDiaryModel(
      id: 'dir-1',
      studentId: 'std-101',
      studentName: 'Muhammad Bilal',
      rollNumber: 'FAIZ-2024-001',
      department: 'Hifz-ul-Quran (Class 5A)',
      subject: 'Sabaq Daur (Quran)',
      teacherName: 'Qari Tariq Ali',
      date: DateTime.now(),
      classwork: 'Recited Surah Al-Kahf verses 1 to 20 with Tajweed rules.',
      homework: 'Memorize next 10 verses (verses 21 to 30) for tomorrow morning session.',
      teacherRemarks: 'Excellent pronunciation and Madd rules application.',
      instructions: 'Review Makharij carefully with audio revision.',
      isCompleted: false,
    ),
    StudentDiaryModel(
      id: 'dir-2',
      studentId: 'std-101',
      studentName: 'Muhammad Bilal',
      rollNumber: 'FAIZ-2024-001',
      department: 'Hifz-ul-Quran (Class 5A)',
      subject: 'Arabic & Islamic Studies',
      teacherName: 'Maulana Ghani Ahmad',
      date: DateTime.now(),
      classwork: 'Chapter 4: Basic Fiqh of Taharah and Salah conditions.',
      homework: 'Complete workbook exercise questions 1 to 5 on Page 24.',
      teacherRemarks: 'Good participation in class discussion.',
      instructions: 'Submit written homework in first period.',
      isCompleted: true,
    ),
    StudentDiaryModel(
      id: 'dir-3',
      studentId: 'std-102',
      studentName: 'Zubair Usman',
      rollNumber: 'FAIZ-2024-002',
      department: 'Dars-e-Nizami (Class 6B)',
      subject: 'Arabic Grammar (Nahw)',
      teacherName: 'Maulana Ghani Ahmad',
      date: DateTime.now(),
      classwork: 'Huroof-e-Jarr rules & application in sentence construction.',
      homework: 'Write 10 sentences identifying prepositional phrases in Arabic.',
      teacherRemarks: 'Needs more practice in word inflection (I’rab).',
      instructions: 'Refer to Hidayat-un-Nahw Chapter 2.',
      isCompleted: false,
    ),
  ];

  DiaryRemoteDataSourceImpl({this.supabaseService});

  @override
  Future<List<StudentDiaryModel>> getDiaryForStudent(String rollNumber) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final data = await supabaseService!.client
            .from('student_diaries')
            .select()
            .eq('roll_number', rollNumber)
            .order('date', ascending: false);

        final list = (data as List).map((json) => StudentDiaryModel.fromJson(json)).toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }

    return _localMockDiaries.where((d) => d.rollNumber.toLowerCase() == rollNumber.toLowerCase()).toList();
  }

  @override
  Future<List<StudentDiaryModel>> getDiaryForDepartment(String department) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final data = await supabaseService!.client
            .from('student_diaries')
            .select()
            .ilike('department', '%$department%')
            .order('date', ascending: false);

        final list = (data as List).map((json) => StudentDiaryModel.fromJson(json)).toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }

    return _localMockDiaries.where((d) => d.department.toLowerCase().contains(department.toLowerCase())).toList();
  }

  @override
  Future<void> submitDiaryEntry(StudentDiaryModel entry) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        await supabaseService!.client.from('student_diaries').insert(entry.toJson());
        return;
      } catch (_) {}
    }

    _localMockDiaries.insert(0, entry);
  }
}
