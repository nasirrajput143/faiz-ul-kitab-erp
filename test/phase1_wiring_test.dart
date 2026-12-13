import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/datasources/diary_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/datasources/results_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/notices/data/datasources/notices_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/notices/data/models/notice_model.dart';
import 'package:faiz_ul_kitab/features/timetable/data/datasources/timetable_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';

/// Phase 1 regression tests:
///  * diary/results/notices/timetable are wired to the real Supabase
///    client (previously the service was never injected, so they always
///    served in-memory demo data);
///  * with Supabase uninitialized they fail loudly instead of serving
///    demo data;
///  * mock-auth is gone;
///  * insert payloads omit UI-generated text ids so Postgres can
///    generate uuids (and the old const-list timetable crash is gone
///    because there is no in-memory list anymore).
void main() {
  bool isNotInitialized(Object e) =>
      e.toString().contains('Supabase is not initialized');

  group('wired datasources fail loudly when Supabase is not initialized', () {
    test('diary', () async {
      final ds = DiaryRemoteDataSourceImpl();
      expect(() => ds.getDiaryForStudent('FK-2026-001'),
          throwsA(predicate(isNotInitialized)));
      expect(() => ds.getDiaryForDepartment('Hifz'),
          throwsA(predicate(isNotInitialized)));
    });

    test('results', () async {
      final ds = ResultsRemoteDataSourceImpl();
      expect(() => ds.getAllResults(), throwsA(predicate(isNotInitialized)));
      expect(() => ds.getResultsForStudent('FK-2026-001'),
          throwsA(predicate(isNotInitialized)));
    });

    test('notices', () async {
      final ds = NoticesRemoteDataSourceImpl();
      expect(() => ds.getAllNotices(), throwsA(predicate(isNotInitialized)));
      expect(() => ds.getNoticesForRole(role: 'admin'),
          throwsA(predicate(isNotInitialized)));
    });

    test('timetable read and add (const-list crash regression)', () async {
      final ds = TimetableRemoteDataSourceImpl();
      expect(() => ds.getAllTimetableEntries(),
          throwsA(predicate(isNotInitialized)));
      final entry = TimetableModel(
        id: 'tt-123',
        department: 'Hifz-ul-Quran (Class 5A)',
        dayOfWeek: 'Monday',
        periodName: 'Period 1',
        startTime: '08:00 AM',
        endTime: '09:30 AM',
        subject: 'Sabaq',
        teacherName: 'Qari Tariq Ali',
        roomNumber: 'Hifz Hall A',
      );
      // Previously this mutated a const list and threw UnsupportedError;
      // now it reaches the (uninitialized) backend and fails clearly.
      expect(() => ds.addTimetableEntry(entry),
          throwsA(predicate(isNotInitialized)));
    });

    test('auth has no mock fallback', () async {
      final ds = AuthRemoteDataSourceImpl();
      expect(
        () => ds.signInWithEmail(
            email: 'admin@example.com', password: 'secret123'),
        throwsA(predicate(isNotInitialized)),
      );
      expect(await ds.getCurrentUser(), isNull);
    });
  });

  group('toSupabaseJson payloads', () {
    test('diary omits text id and non-uuid student_id', () {
      final entry = StudentDiaryModel(
        id: 'dir-123456',
        studentId: 'std-101',
        studentName: 'Muhammad Bilal',
        rollNumber: 'FAIZ-2024-001',
        department: 'Hifz-ul-Quran (Class 5A)',
        subject: 'Sabaq',
        teacherName: 'Qari Tariq Ali',
        date: DateTime(2026, 12, 13),
        classwork: 'Recited verses',
        homework: 'Memorize next verses',
      );
      final json = entry.toSupabaseJson();
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('student_id'), isFalse);
      expect(json['roll_number'], 'FAIZ-2024-001');
      expect(json['date'], '2026-12-13');
    });

    test('diary keeps real uuid ids', () {
      final entry = StudentDiaryModel(
        id: '123e4567-e89b-12d3-a456-426614174000',
        studentId: '987fcdeb-51a2-43d7-9012-345678901234',
        studentName: 'Muhammad Bilal',
        rollNumber: 'FAIZ-2024-001',
        department: 'Hifz',
        subject: 'Sabaq',
        teacherName: 'Qari Tariq Ali',
        date: DateTime(2026, 12, 13),
        classwork: '',
        homework: '',
      );
      final json = entry.toSupabaseJson();
      expect(json['id'], '123e4567-e89b-12d3-a456-426614174000');
      expect(json['student_id'], '987fcdeb-51a2-43d7-9012-345678901234');
    });

    test('result, notice and timetable omit text ids', () {
      final result = ExamResultModel(
        id: 'res-123',
        studentId: 'std-1',
        studentName: 'Muhammad Ali',
        rollNumber: 'FK-2026-001',
        examTitle: 'Mid-Term',
        department: 'Hifz',
        subject: 'Tajweed',
        totalMarks: 100,
        obtainedMarks: 94,
        percentage: 94,
        grade: 'A+',
        teacherRemarks: '',
        examDate: DateTime(2026, 6, 15),
      );
      expect(result.toSupabaseJson().containsKey('id'), isFalse);
      expect(result.toSupabaseJson().containsKey('student_id'), isFalse);

      final notice = NoticeModel(
        id: 'nt-123',
        title: 'Notice',
        content: 'Content',
        category: 'General',
        priority: 'Normal',
        targetAudience: 'All',
        authorName: 'Administrator',
        createdAt: DateTime(2026, 12, 13),
      );
      expect(notice.toSupabaseJson().containsKey('id'), isFalse);
      expect(notice.toSupabaseJson()['title'], 'Notice');

      final entry = TimetableModel(
        id: 'tt-123',
        department: 'Hifz',
        dayOfWeek: 'Monday',
        periodName: 'Period 1',
        startTime: '08:00 AM',
        endTime: '09:30 AM',
        subject: 'Sabaq',
        teacherName: 'Qari Tariq Ali',
        roomNumber: 'Hall A',
      );
      expect(entry.toSupabaseJson().containsKey('id'), isFalse);
      expect(entry.toSupabaseJson()['day_of_week'], 'Monday');
    });
  });
}
