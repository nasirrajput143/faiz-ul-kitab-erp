import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/system_release/data/datasources/release_local_datasource.dart';
import 'package:faiz_ul_kitab/features/system_release/data/repositories/release_repository_impl.dart';
import 'package:faiz_ul_kitab/features/system_release/presentation/bloc/release_bloc.dart';
import 'package:faiz_ul_kitab/features/system_release/presentation/bloc/release_event.dart';
import 'package:faiz_ul_kitab/features/system_release/presentation/bloc/release_state.dart';

void main() {
  late ReleaseBloc releaseBloc;
  late ReleaseRepositoryImpl repository;

  setUp(() {
    repository = ReleaseRepositoryImpl(
      localDataSource: ReleaseLocalDataSourceImpl(),
    );
    releaseBloc = ReleaseBloc(repository: repository);
  });

  tearDown(() {
    releaseBloc.close();
  });

  test('initial state should be ReleaseInitial', () {
    expect(releaseBloc.state, equals(ReleaseInitial()));
  });

  test('should emit [ReleaseLoading, ReleaseLoaded] when LoadReleaseStatusEvent is added', () async {
    final expectedStates = [
      ReleaseLoading(),
      isA<ReleaseLoaded>().having(
        (state) => state.status.modulesVerified,
        'modules verified count',
        equals(8),
      ),
    ];

    expectLater(releaseBloc.stream, emitsInOrder(expectedStates));

    releaseBloc.add(LoadReleaseStatusEvent());
  });

  test('should run system diagnostic and emit ReleaseLoaded with production status', () async {
    final expectedStates = [
      ReleaseLoading(),
      isA<ReleaseLoaded>().having(
        (state) => state.status.isProductionReady,
        'is production ready',
        isTrue,
      ),
    ];

    expectLater(releaseBloc.stream, emitsInOrder(expectedStates));

    releaseBloc.add(RunSystemDiagnosticEvent());
  });
}
