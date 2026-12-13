import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_event.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

void main() {
  late AuthBloc authBloc;
  late AuthRepositoryImpl repository;

  setUp(() {
    repository = AuthRepositoryImpl(
      remoteDataSource: AuthRemoteDataSourceImpl(),
    );
    authBloc = AuthBloc(repository: repository);
  });

  tearDown(() {
    authBloc.close();
  });

  test('initial state should be AuthInitial', () {
    expect(authBloc.state, equals(AuthInitial()));
  });

  test('should emit [AuthLoading, UnauthenticatedState] when CheckAuthStatusEvent is added without session', () async {
    final expectedStates = [
      AuthLoading(),
      UnauthenticatedState(),
    ];

    expectLater(authBloc.stream, emitsInOrder(expectedStates));

    authBloc.add(CheckAuthStatusEvent());
  });

  test('should sign in user and emit AuthenticatedState', () async {
    final expectedStates = [
      AuthLoading(),
      isA<AuthenticatedState>().having(
        (state) => state.user.email,
        'user email',
        equals('teacher@faizulkitab.edu.pk'),
      ),
    ];

    expectLater(authBloc.stream, emitsInOrder(expectedStates));

    authBloc.add(const SignInEvent(
      email: 'teacher@faizulkitab.edu.pk',
      password: 'password123',
    ));
  });
}
