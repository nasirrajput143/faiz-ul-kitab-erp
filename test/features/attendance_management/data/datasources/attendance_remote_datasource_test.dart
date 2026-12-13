import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

/// Phase 1: no fallback demo roster. Uninitialized Supabase fails
/// loudly on reads and writes alike.
void main() {
  late AttendanceRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = AttendanceRemoteDataSourceImpl(supabaseService: null);
  });

  group('AttendanceRemoteDataSourceImpl (uninitialized guard)', () {
    test('getDailyRoster throws when Supabase is not initialized', () async {
      expect(
        () => remoteDataSource.getDailyRoster(DateTime.now()),
        throwsA(predicate(
            (e) => e.toString().contains('Supabase is not initialized'))),
      );
    });

    test('submitAttendance throws when Supabase is not initialized',
        () async {
      final sampleRecord = AttendanceRecordModel(
        id: '123e4567-e89b-12d3-a456-426614174000',
        personId: '987fcdeb-51a2-43d7-9012-345678901234',
        name: 'Muhammad Ali',
        rollOrEmployeeNumber: 'FK-2026-001',
        type: 'student',
        date: DateTime.now(),
        status: AttendanceStatus.present,
        departmentOrGrade: 'Hifz Department',
      );

      expect(
        () => remoteDataSource.submitAttendance([sampleRecord]),
        throwsA(predicate(
            (e) => e.toString().contains('Supabase is not initialized'))),
      );
    });

    test('getAttendanceHistory throws when Supabase is not initialized',
        () async {
      expect(
        () => remoteDataSource.getAttendanceHistory(),
        throwsA(predicate(
            (e) => e.toString().contains('Supabase is not initialized'))),
      );
    });
  });
}
