import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

void main() {
  late AttendanceRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = AttendanceRemoteDataSourceImpl(supabaseService: null);
  });

  group('AttendanceRemoteDataSourceImpl (Offline / Standalone Guard)', () {
    test('getDailyRoster returns fallback offline roster when Supabase client is not initialized', () async {
      final roster = await remoteDataSource.getDailyRoster(DateTime.now());
      expect(roster.isNotEmpty, isTrue);
      expect(roster.first.name, equals('Muhammad Ali'));
    });

    test('submitAttendance should throw clear Exception when Supabase client is not available', () async {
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
        () async => await remoteDataSource.submitAttendance([sampleRecord]),
        throwsA(predicate((e) => e.toString().contains('Supabase client is not available'))),
      );
    });

    test('getAttendanceHistory returns offline records when Supabase client is not initialized', () async {
      final history = await remoteDataSource.getAttendanceHistory();
      expect(history.isNotEmpty, isTrue);
    });
  });
}
