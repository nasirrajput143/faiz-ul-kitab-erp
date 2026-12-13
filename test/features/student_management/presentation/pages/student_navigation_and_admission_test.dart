import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/core/router/app_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/pages/student_admission_page.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/pages/student_profile_page.dart';

class FakeAdminAuthBloc extends AuthBloc {
  FakeAdminAuthBloc()
      : super(
          repository: AuthRepositoryImpl(
            remoteDataSource: AuthRemoteDataSourceImpl(),
          ),
        ) {
    emit(
      const AuthenticatedState(
        UserProfile(
          id: 'admin_1',
          fullName: 'Admin Nasir',
          email: 'admin@madrasa.com',
          role: UserRole.admin,
        ),
      ),
    );
  }
}

void main() {
  group('Student New Admission Navigation and Form Isolation Tests', () {
    testWidgets(
        'StudentAdmissionPage renders completely blank form in Create mode',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: StudentAdmissionPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify page title
      expect(find.text('Student Admission Form'), findsOneWidget);
      expect(find.text('New Student Admission'), findsOneWidget);

      // Verify that no existing student data (e.g. Muhammad Ali) is preloaded
      expect(find.text('Muhammad Ali'), findsNothing);
      expect(find.text('FK-2026-001'), findsNothing);
      expect(find.text('Tariq Ali'), findsNothing);

      // Verify text fields exist and are empty
      final textFields = find.byType(TextFormField);
      // Phase 6a: roll, name, father, department (free-text fallback
      // while structure is not set up), phone, plus optional guardian
      // relation, phone 2, address, previous school, B-form.
      expect(textFields, findsNWidgets(10));

      for (int i = 0; i < 10; i++) {
        final formField = tester.widget<TextFormField>(textFields.at(i));
        expect(formField.controller?.text, isEmpty);
      }

      // Verify submit button exists
      expect(find.text('Submit Admission'), findsOneWidget);
    });

    testWidgets(
        'AppRouter routes /students/new to StudentAdmissionPage and not StudentProfilePage',
        (tester) async {
      final fakeAuthBloc = FakeAdminAuthBloc();
      final router = AppRouter.createRouter(
        fakeAuthBloc,
        initialLocation: RouteNames.studentAdmissionPath,
      );

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: fakeAuthBloc,
          child: MaterialApp.router(
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // StudentAdmissionPage must be rendered
      expect(find.byType(StudentAdmissionPage), findsOneWidget);
      // StudentProfilePage must NOT be rendered
      expect(find.byType(StudentProfilePage), findsNothing);
      expect(find.text('Muhammad Ali'), findsNothing);

      fakeAuthBloc.close();
    });

    testWidgets(
        'AppRouter routes /students/:id to StudentProfilePage for existing student',
        (tester) async {
      final fakeAuthBloc = FakeAdminAuthBloc();
      final router = AppRouter.createRouter(
        fakeAuthBloc,
        initialLocation: '/students/std_rem_1',
      );

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: fakeAuthBloc,
          child: MaterialApp.router(
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // StudentProfilePage must be rendered
      expect(find.byType(StudentProfilePage), findsOneWidget);
      // StudentAdmissionPage must NOT be rendered
      expect(find.byType(StudentAdmissionPage), findsNothing);

      fakeAuthBloc.close();
    });
  });
}
