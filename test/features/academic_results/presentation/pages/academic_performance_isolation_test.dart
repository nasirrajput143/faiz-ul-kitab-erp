import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/datasources/results_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/academic_results/presentation/pages/academic_performance_page.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

import '../../../../helpers/fake_auth_remote_datasource.dart';

class FakeAdminAuthBloc extends AuthBloc {
  FakeAdminAuthBloc()
      : super(
          repository: AuthRepositoryImpl(
            remoteDataSource:
                FakeAuthRemoteDataSource(roleOnSignIn: UserRole.admin),
          ),
        ) {
    emit(
      const AuthenticatedState(
        UserProfile(
          id: 'admin_1',
          fullName: 'Nasir Rajput',
          email: 'nasirrajput1987@gmail.com',
          role: UserRole.admin,
        ),
      ),
    );
  }
}

/// In-memory results keyed strictly by roll number, mirroring the real
/// datasource contract. Phase 1 removed demo results, so isolation is
/// verified against explicitly seeded data.
class FakeResultsDataSource implements ResultsRemoteDataSource {
  final Map<String, List<ExamResultModel>> byRoll;
  FakeResultsDataSource(this.byRoll);

  @override
  Future<List<ExamResultModel>> getResultsForStudent(String rollNumber) async =>
      byRoll[rollNumber] ?? [];

  @override
  Future<List<ExamResultModel>> getResultsForDepartment(
          String department) async =>
      byRoll.values
          .expand((e) => e)
          .where((r) => r.department == department)
          .toList();

  @override
  Future<List<ExamResultModel>> getAllResults() async =>
      byRoll.values.expand((e) => e).toList();

  @override
  Future<void> submitExamResult(ExamResultModel result) async {
    byRoll.putIfAbsent(result.rollNumber, () => []).add(result);
  }

  @override
  Future<void> deleteResult(String id) async {
    for (final results in byRoll.values) {
      results.removeWhere((r) => r.id == id);
    }
  }
}

class FakeAttendanceDataSource implements AttendanceRemoteDataSource {
  @override
  Future<List<AttendanceRecordModel>> getDailyRoster(DateTime date,
          {String? type, String? department}) async =>
      [];

  @override
  Future<void> submitAttendance(List<AttendanceRecordModel> records) async {}

  @override
  Future<List<AttendanceRecordModel>> getAttendanceHistory(
          {String? personId,
          String? type,
          String? department,
          DateTime? startDate,
          DateTime? endDate}) async =>
      [];

  @override
  Future<List<AttendanceRecordModel>> getAttendanceByDate(
          DateTime date) async =>
      [];
}

class FakeHifzDataSource implements HifzRemoteDataSource {
  @override
  Future<List<HifzRecordModel>> getHifzRecords() async => [];

  @override
  Future<List<HifzRecordModel>> getHifzRecordsForStudent(
          String studentId) async =>
      [];

  @override
  Future<void> saveHifzRecord(HifzRecordModel record) async {}

  @override
  Future<void> deleteHifzRecord(String recordId) async {}

  @override
  Future<void> markHifzCompleted({
    required String studentId,
    required DateTime completedAt,
    required String sanadNumber,
  }) async {}
}

class FakeStudentDataSource implements StudentRemoteDataSource {
  final List<StudentModel> students;
  FakeStudentDataSource(this.students);

  @override
  Future<List<StudentModel>> getStudents() async => students;

  @override
  Future<StudentModel?> getStudentById(String id) async {
    for (final s in students) {
      if (s.id == id || s.rollNumber == id) return s;
    }
    return null;
  }

  @override
  Future<StudentModel?> getStudentByUserId(String userId) async => null;

  @override
  Future<StudentModel?> getStudentByEmail(String email) async => null;

  @override
  Future<void> addStudent(StudentModel student) async => students.add(student);

  @override
  Future<StudentModel> updateStudent(StudentModel student) async => student;
}

StudentModel _student(String id, String roll, String name) => StudentModel(
      id: id,
      rollNumber: roll,
      fullName: name,
      fatherName: 'nasir',
      gradeOrDepartment: 'hifz',
      isHifzStudent: true,
      guardianPhone: '03001234567',
      admissionDate: DateTime(2026, 11, 20),
      isActive: true,
    );

void main() {
  group('Full Performance Report Student Isolation Tests', () {
    test(
        'getStudentByEmail returns null for unrecognized admin email instead of Muhammad Ali',
        () async {
      final ds = FakeStudentDataSource(
          [_student('std_1', 'FK-2026-001', 'Muhammad Ali')]);
      final result = await ds.getStudentByEmail('nasirrajput1987@gmail.com');
      expect(result, isNull);
    });

    testWidgets(
        'Opening Huzaifa Performance Report shows only Huzaifa and No Records Available',
        (tester) async {
      final huzaifa = _student('uuid-huzaifa-010', '010', 'huzaifa');
      final authBloc = FakeAdminAuthBloc();

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            home: AcademicPerformancePage(
              studentId: huzaifa.id,
              initialStudent: huzaifa,
              // Another student's results exist in the backend; Huzaifa's
              // report must still show only his own (empty) records.
              resultsDataSource: FakeResultsDataSource({
                'FK-2026-001': [
                  ExamResultModel(
                    id: 'res-1',
                    studentId: 'std_1',
                    studentName: 'Muhammad Ali',
                    rollNumber: 'FK-2026-001',
                    examTitle: 'Mid-Term Examination 2026',
                    department: 'hifz',
                    subject: 'Tajweed',
                    totalMarks: 100,
                    obtainedMarks: 96,
                    percentage: 96,
                    grade: 'A+',
                    teacherRemarks: '',
                    examDate: DateTime(2026, 6, 15),
                  ),
                ],
              }),
              attendanceDataSource: FakeAttendanceDataSource(),
              hifzDataSource: FakeHifzDataSource(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Must show Huzaifa's header and empty state, never Muhammad Ali or 96%
      expect(find.text('huzaifa (010)'), findsOneWidget);
      expect(find.text('Muhammad Ali'), findsNothing);
      expect(find.text('FK-2026-001'), findsNothing);
      expect(find.text('Score: 96.0%'), findsNothing);
      expect(find.text('94.5%'), findsNothing);
      expect(find.text('Para 14 (Sabqi Revision)'), findsNothing);
      expect(find.text('N/A'), findsOneWidget);
      expect(find.text('No Records Available'), findsOneWidget);
      expect(find.text('No examination records available.'), findsOneWidget);

      authBloc.close();
    });

    testWidgets(
        'Opening Muhammad Ali Performance Report shows Muhammad Ali data',
        (tester) async {
      final ali = _student('std_1', 'FK-2026-001', 'Muhammad Ali');
      final authBloc = FakeAdminAuthBloc();

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            home: AcademicPerformancePage(
              studentId: ali.id,
              initialStudent: ali,
              resultsDataSource: FakeResultsDataSource({
                'FK-2026-001': [
                  ExamResultModel(
                    id: 'res-1',
                    studentId: 'std_1',
                    studentName: 'Muhammad Ali',
                    rollNumber: 'FK-2026-001',
                    examTitle: 'Mid-Term Examination 2026',
                    department: 'hifz',
                    subject: 'Tajweed',
                    totalMarks: 100,
                    obtainedMarks: 94,
                    percentage: 94,
                    grade: 'A+',
                    teacherRemarks: '',
                    examDate: DateTime(2026, 6, 15),
                  ),
                ],
              }),
              attendanceDataSource: FakeAttendanceDataSource(),
              hifzDataSource: FakeHifzDataSource(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AcademicPerformancePage), findsOneWidget);
      expect(find.text('Muhammad Ali (FK-2026-001)'), findsOneWidget);
      expect(find.text('huzaifa (010)'), findsNothing);

      authBloc.close();
    });
  });
}
