import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/pages/login_page.dart';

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

  Widget buildTestableWidget() {
    return MaterialApp(
      home: BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: const LoginPage(),
      ),
    );
  }

  testWidgets('LoginPage renders header, text fields, and sign in button', (WidgetTester tester) async {
    await tester.pumpWidget(buildTestableWidget());
    await tester.pumpAndSettle();

    expect(find.text('فیض الکتاب ERP'), findsOneWidget);
    expect(find.text('Email Address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Sign In / لاگ ان'), findsOneWidget);
  });

  testWidgets('LoginPage shows validation errors when fields are empty', (WidgetTester tester) async {
    await tester.pumpWidget(buildTestableWidget());
    await tester.pumpAndSettle();

    final button = find.text('Sign In / لاگ ان');
    await tester.tap(button);
    await tester.pump();

    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
  });
}
