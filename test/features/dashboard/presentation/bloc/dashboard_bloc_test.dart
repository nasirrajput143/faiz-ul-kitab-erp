import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/models/dashboard_stats_model.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_state.dart';

void main() {
  late DashboardBloc dashboardBloc;
  late DashboardRepositoryImpl repository;

  setUp(() {
    // Phase 2: local store returns zero stats; seed it explicitly.
    repository = DashboardRepositoryImpl(
      localDataSource: DashboardLocalDataSourceImpl(
        initialStats: const DashboardStatsModel(
          totalStudents: 12,
          totalStaff: 3,
          studentAttendancePercentage: 100,
          staffAttendancePercentage: 100,
          monthlyFeeCollected: 0,
          outstandingFees: 0,
          hifzStudentsCount: 4,
          hifzCompletionsThisMonth: 0,
          recentActivities: [],
          notices: [],
        ),
      ),
    );
    dashboardBloc = DashboardBloc(repository: repository);
  });

  tearDown(() {
    dashboardBloc.close();
  });

  test('initial state should be DashboardInitial', () {
    expect(dashboardBloc.state, equals(DashboardInitial()));
  });

  test(
      'should emit [DashboardLoading, DashboardLoaded] with correct Madrasa ERP metrics',
      () async {
    final expectedStates = [
      DashboardLoading(),
      isA<DashboardLoaded>().having(
        (state) => state.stats.totalStudents,
        'totalStudents',
        equals(12),
      ),
    ];

    expectLater(dashboardBloc.stream, emitsInOrder(expectedStates));

    dashboardBloc.add(LoadDashboardData());
  });
}
