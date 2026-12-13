import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/repositories/attendance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

class FakeRemoteDataSource implements AttendanceRemoteDataSource {
  bool shouldThrow = false;
  List<AttendanceRecordModel> submittedRecords = [];

  final List<AttendanceRecordModel> mockList = [
    AttendanceRecordModel(
      id: 'rem_1',
      personId: 'uuid_std_1',
      name: 'Muhammad Ali',
      rollOrEmployeeNumber: 'FK-2026-001',
      type: 'student',
      date: DateTime(2026, 11, 28),
      status: AttendanceStatus.present,
      departmentOrGrade: 'Hifz Department',
    ),
    AttendanceRecordModel(
      id: 'rem_2',
      personId: 'uuid_std_2',
      name: 'Usman Ghani',
      rollOrEmployeeNumber: 'FK-2026-002',
      type: 'student',
      date: DateTime(2026, 11, 28),
      status: AttendanceStatus.absent,
      departmentOrGrade: 'Dars-e-Nizami',
    ),
  ];

  @override
  Future<List<AttendanceRecordModel>> getDailyRoster(
    DateTime date, {
    String? type,
    String? department,
  }) async {
    if (shouldThrow) throw Exception('Database connection error');
    return mockList;
  }

  @override
  Future<void> submitAttendance(List<AttendanceRecordModel> records) async {
    if (shouldThrow) throw Exception('Supabase 42501 permission denied');
    submittedRecords = List.from(records);
  }

  @override
  Future<List<AttendanceRecordModel>> getAttendanceHistory({
    String? personId,
    String? type,
    String? department,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (shouldThrow) throw Exception('Database error');
    return mockList;
  }

  @override
  Future<List<AttendanceRecordModel>> getAttendanceByDate(DateTime date) async {
    if (shouldThrow) throw Exception('Database error');
    return mockList;
  }
}

void main() {
  late AttendanceRepositoryImpl repository;
  late FakeRemoteDataSource fakeRemoteDataSource;
  late AttendanceLocalDataSourceImpl localDataSource;

  setUp(() {
    fakeRemoteDataSource = FakeRemoteDataSource();
    localDataSource = AttendanceLocalDataSourceImpl();
    repository = AttendanceRepositoryImpl(
      localDataSource: localDataSource,
      remoteDataSource: fakeRemoteDataSource,
    );
  });

  group('AttendanceRepositoryImpl', () {
    test('getDailyRoster returns remote roster when remoteDataSource succeeds',
        () async {
      final result = await repository.getDailyRoster(DateTime.now());

      expect(result.length, equals(2));
      expect(result.first.name, equals('Muhammad Ali'));
      expect(result.first.personId, equals('uuid_std_1'));
    });

    test('getDailyRoster propagates remote errors (no silent local fallback)',
        () async {
      fakeRemoteDataSource.shouldThrow = true;

      expect(
        () => repository.getDailyRoster(DateTime.now()),
        throwsA(predicate(
            (e) => e.toString().contains('Database connection error'))),
      );
    });

    test('submitAttendance calls remoteDataSource and records submitted items',
        () async {
      final records = [
        AttendanceRecord(
          id: 'rem_1',
          personId: 'uuid_std_1',
          name: 'Muhammad Ali',
          rollOrEmployeeNumber: 'FK-2026-001',
          type: 'student',
          date: DateTime(2026, 11, 28),
          status: AttendanceStatus.leave,
          departmentOrGrade: 'Hifz Department',
        ),
      ];

      await repository.submitAttendance(records);

      expect(fakeRemoteDataSource.submittedRecords.length, equals(1));
      expect(fakeRemoteDataSource.submittedRecords.first.status,
          equals(AttendanceStatus.leave));
    });

    test(
        'submitAttendance throws and does not silently swallow database errors',
        () async {
      fakeRemoteDataSource.shouldThrow = true;

      final records = [
        AttendanceRecord(
          id: 'rem_1',
          personId: 'uuid_std_1',
          name: 'Muhammad Ali',
          rollOrEmployeeNumber: 'FK-2026-001',
          type: 'student',
          date: DateTime(2026, 11, 28),
          status: AttendanceStatus.absent,
          departmentOrGrade: 'Hifz Department',
        ),
      ];

      expect(
        () async => await repository.submitAttendance(records),
        throwsA(isA<Exception>()),
      );
    });

    test('getAttendanceStats accurately computes daily statistics', () async {
      final stats =
          await repository.getAttendanceStats(date: DateTime(2026, 11, 28));

      expect(stats['total'], equals(2));
      expect(stats['present'], equals(1));
      expect(stats['absent'], equals(1));
      expect(stats['attendanceRate'], equals(50.0));
    });

    test('getMonthlyAttendanceStats aggregates history correctly', () async {
      final stats = await repository.getMonthlyAttendanceStats(
        year: 2026,
        month: 11,
      );

      expect(stats['totalDaysTracked'], equals(2));
      expect(stats['presentDays'], equals(1));
      expect(stats['absentDays'], equals(1));
      expect(stats['overallRate'], equals(50.0));
    });
  });
}
