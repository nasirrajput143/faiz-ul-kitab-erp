import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/datasources/reports_local_datasource.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/repositories/reports_repository_impl.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/bloc/reports_bloc.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/bloc/reports_event.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/bloc/reports_state.dart';

void main() {
  late ReportsBloc reportsBloc;
  late ReportsRepositoryImpl repository;

  setUp(() {
    repository = ReportsRepositoryImpl(
      localDataSource: ReportsLocalDataSourceImpl(),
    );
    reportsBloc = ReportsBloc(repository: repository);
  });

  tearDown(() {
    reportsBloc.close();
  });

  test('initial state should be ReportsInitial', () {
    expect(reportsBloc.state, equals(ReportsInitial()));
  });

  test('should emit [ReportsLoading, ReportsLoaded] when LoadReportsEvent is added', () async {
    final expectedStates = [
      ReportsLoading(),
      isA<ReportsLoaded>().having(
        (state) => state.reports.length,
        'reports count',
        equals(4),
      ),
    ];

    expectLater(reportsBloc.stream, emitsInOrder(expectedStates));

    reportsBloc.add(LoadReportsEvent());
  });

  test('should filter reports by category and emit ReportsLoaded', () async {
    final expectedStates = [
      ReportsLoading(),
      isA<ReportsLoaded>().having(
        (state) => state.reports.length,
        'filtered reports count',
        equals(1),
      ),
    ];

    expectLater(reportsBloc.stream, emitsInOrder(expectedStates));

    reportsBloc.add(const FilterReportsByCategoryEvent(ReportCategory.financial));
  });
}
