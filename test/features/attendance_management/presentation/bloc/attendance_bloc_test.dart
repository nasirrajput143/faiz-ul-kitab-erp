import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/repositories/attendance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/repositories/attendance_repository.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_bloc.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_event.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_state.dart';

class FailingAttendanceRepository implements AttendanceRepository {
  @override
  Future<List<AttendanceRecord>> getDailyRoster(
    DateTime date, {
    String? type,
    String? department,
  }) async {
    throw Exception('Connection failed');
  }

  @override
  Future<void> submitAttendance(List<AttendanceRecord> records) async {
    throw Exception('Supabase 42501 permission denied');
  }

  @override
  Future<List<AttendanceRecord>> getAttendanceHistory({
    String? personId,
    String? type,
    String? department,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    throw Exception('Database query failed');
  }

  @override
  Future<Map<String, dynamic>> getAttendanceStats({
    required DateTime date,
    String? department,
  }) async {
    throw Exception('Stats failed');
  }

  @override
  Future<Map<String, dynamic>> getMonthlyAttendanceStats({
    required int year,
    required int month,
    String? department,
  }) async {
    throw Exception('Monthly failed');
  }
}

void main() {
  late AttendanceBloc attendanceBloc;
  late AttendanceRepositoryImpl repository;

  setUp(() {
    repository = AttendanceRepositoryImpl(
      localDataSource: AttendanceLocalDataSourceImpl(initialRecords: [
        AttendanceRecordModel(
          id: 'att_1',
          personId: 'std_1',
          name: 'Muhammad Ali',
          rollOrEmployeeNumber: 'FK-2026-001',
          type: 'student',
          date: DateTime.now(),
          status: AttendanceStatus.present,
          departmentOrGrade: 'Hifz Department',
        ),
        AttendanceRecordModel(
          id: 'att_2',
          personId: 'std_2',
          name: 'Usman Ghani',
          rollOrEmployeeNumber: 'FK-2026-002',
          type: 'student',
          date: DateTime.now(),
          status: AttendanceStatus.absent,
          departmentOrGrade: 'Dars-e-Nizami',
        ),
      ]),
    );
    attendanceBloc = AttendanceBloc(repository: repository);
  });

  tearDown(() {
    attendanceBloc.close();
  });

  group('AttendanceBloc', () {
    test('initial state should be AttendanceInitial', () {
      expect(attendanceBloc.state, equals(AttendanceInitial()));
    });

    test(
        'should emit [AttendanceLoading, AttendanceRosterLoaded] when LoadDailyRoster is added',
        () async {
      final expectedStates = [
        AttendanceLoading(),
        isA<AttendanceRosterLoaded>().having(
          (state) => state.roster.isNotEmpty,
          'roster has items',
          isTrue,
        ),
      ];

      expectLater(attendanceBloc.stream, emitsInOrder(expectedStates));

      attendanceBloc.add(LoadDailyRoster(DateTime.now()));
    });

    test('should toggle attendance status in roster state', () async {
      attendanceBloc.add(LoadDailyRoster(DateTime.now()));
      await untilCalled(() => attendanceBloc.state is AttendanceRosterLoaded);

      final state = attendanceBloc.state as AttendanceRosterLoaded;
      final targetId = state.roster.first.id;

      attendanceBloc.add(ToggleAttendanceStatus(
        recordId: targetId,
        newStatus: AttendanceStatus.leave,
      ));

      await expectLater(
        attendanceBloc.stream,
        emits(
          isA<AttendanceRosterLoaded>().having(
            (s) => s.roster.firstWhere((r) => r.id == targetId).status,
            'updated status to leave',
            equals(AttendanceStatus.leave),
          ),
        ),
      );
    });

    test('should filter roster by search query and department', () async {
      attendanceBloc.add(LoadDailyRoster(DateTime.now()));
      await untilCalled(() => attendanceBloc.state is AttendanceRosterLoaded);

      attendanceBloc.add(const FilterRosterEvent(
        searchQuery: 'Ali',
        department: 'Hifz Department',
        statusFilter: 'all',
      ));

      await expectLater(
        attendanceBloc.stream,
        emits(
          isA<AttendanceRosterLoaded>().having(
            (s) => s.displayedRoster.every((r) => r.name.contains('Ali')),
            'all filtered items contain Ali',
            isTrue,
          ),
        ),
      );
    });

    test(
        'should emit [AttendanceLoading, AttendanceSubmitSuccess, AttendanceRosterLoaded] on submit',
        () async {
      attendanceBloc.add(LoadDailyRoster(DateTime.now()));
      await untilCalled(() => attendanceBloc.state is AttendanceRosterLoaded);

      final expectedStates = [
        AttendanceLoading(),
        isA<AttendanceSubmitSuccess>(),
        isA<AttendanceRosterLoaded>(),
      ];

      expectLater(attendanceBloc.stream, emitsInOrder(expectedStates));

      attendanceBloc.add(SubmitAttendanceRoster());
    });

    test(
        'should emit [AttendanceLoading, AttendanceError] when repository fails during submit',
        () async {
      final failingBloc =
          AttendanceBloc(repository: FailingAttendanceRepository());

      final expectedStates = [
        AttendanceLoading(),
        isA<AttendanceError>().having(
          (e) => e.message,
          'error message contains 42501',
          contains('42501'),
        ),
      ];

      expectLater(failingBloc.stream, emitsInOrder(expectedStates));

      failingBloc.add(SubmitAttendanceRoster());
    });

    test(
        'should emit [AttendanceLoading, AttendanceHistoryLoaded] when LoadAttendanceHistoryEvent is added',
        () async {
      final expectedStates = [
        AttendanceLoading(),
        isA<AttendanceHistoryLoaded>().having(
          (h) => h.history.isNotEmpty,
          'history loaded',
          isTrue,
        ),
      ];

      expectLater(attendanceBloc.stream, emitsInOrder(expectedStates));

      attendanceBloc.add(const LoadAttendanceHistoryEvent());
    });
  });
}

Future<void> untilCalled(bool Function() condition) async {
  while (!condition()) {
    await Future.delayed(const Duration(milliseconds: 10));
  }
}
