import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_state.dart';

void main() {
  late DashboardBloc dashboardBloc;
  late DashboardRepositoryImpl repository;

  setUp(() {
    repository = DashboardRepositoryImpl(
      localDataSource: DashboardLocalDataSourceImpl(),
    );
    dashboardBloc = DashboardBloc(repository: repository);
  });

  tearDown(() {
    dashboardBloc.close();
  });

  test('initial state should be DashboardInitial', () {
    expect(dashboardBloc.state, equals(DashboardInitial()));
  });

  test('should emit [DashboardLoading, DashboardLoaded] with correct Madrasa ERP metrics', () async {
    final expectedStates = [
      DashboardLoading(),
      isA<DashboardLoaded>().having(
        (state) => state.stats.totalStudents,
        'totalStudents',
        equals(850),
      ),
    ];

    expectLater(dashboardBloc.stream, emitsInOrder(expectedStates));

    dashboardBloc.add(LoadDashboardData());
  });
}
