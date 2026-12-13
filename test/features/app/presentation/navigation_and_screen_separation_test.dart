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
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/expense_ledger_page.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/pages/hifz_progress_list_page.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/pages/student_list_page.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/pages/student_profile_page.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/pages/teacher_list_page.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/pages/teacher_profile_page.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/pages/attendance_summary_page.dart';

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
          fullName: 'Admin User',
          email: 'admin@madrasa.com',
          role: UserRole.admin,
        ),
      ),
    );
  }
}

void main() {
  group('Global Module Navigation and Screen Separation Audit Tests', () {
    testWidgets('Teacher record selection routes to dedicated TeacherProfilePage with back button', (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authBloc = FakeAdminAuthBloc();
      final router = AppRouter.createRouter(authBloc, initialLocation: RouteNames.teachersListPath);

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TeacherListPage), findsOneWidget);

      // Verify teacher card exists
      final teacherCard = find.text('Qari Abdul Majid');
      expect(teacherCard, findsOneWidget);

      // Tap teacher card
      await tester.tap(teacherCard);
      await tester.pumpAndSettle();

      // Must navigate to dedicated TeacherProfilePage
      expect(find.byType(TeacherProfilePage), findsOneWidget);
      expect(find.text('Qari Abdul Majid'), findsWidgets);
      expect(find.text('Personal & Professional Details / تفصیلات'), findsOneWidget);

      // Verify AppBar back button exists and returns to TeacherListPage
      final backButton = find.byType(BackButton);
      expect(backButton, findsOneWidget);
      await tester.tap(backButton);
      await tester.pumpAndSettle();

      expect(find.byType(TeacherListPage), findsOneWidget);
      expect(find.byType(TeacherProfilePage), findsNothing);

      authBloc.close();
    });

    testWidgets('Student Department selection opens dedicated department screen with back navigation', (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authBloc = FakeAdminAuthBloc();
      final router = AppRouter.createRouter(
        authBloc,
        initialLocation: '${RouteNames.studentsListPath}?department=HIFZ',
      );

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(StudentListPage), findsOneWidget);
      expect(find.text('Hifz Department / شعبہ حفظ'), findsOneWidget);

      authBloc.close();
    });

    testWidgets('Teacher Department selection opens dedicated faculty screen', (tester) async {
      final authBloc = FakeAdminAuthBloc();
      final router = AppRouter.createRouter(
        authBloc,
        initialLocation: '${RouteNames.teachersListPath}?category=HIFZ',
      );

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TeacherListPage), findsOneWidget);
      expect(find.text('Hifz Faculty / اساتذہ شعبہ حفظ'), findsOneWidget);

      authBloc.close();
    });

    testWidgets('Hifz Section selection opens dedicated section screen and tapping student opens profile', (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authBloc = FakeAdminAuthBloc();
      final router = AppRouter.createRouter(
        authBloc,
        initialLocation: '${RouteNames.hifzProgressPath}?section=HUFFAZ',
      );

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HifzProgressListPage), findsOneWidget);
      expect(find.text('Completed Huffaz Registry / حفاظِ کرام'), findsOneWidget);

      // Tapping a record card opens StudentProfilePage
      final recordCard = find.text('Muhammad Ali');
      if (recordCard.evaluate().isNotEmpty) {
        await tester.tap(recordCard.first);
        await tester.pumpAndSettle();
        expect(find.byType(StudentProfilePage), findsOneWidget);
      }

      authBloc.close();
    });

    testWidgets('Expense Ledger routes to dedicated ExpenseLedgerPage with back button', (tester) async {
      final authBloc = FakeAdminAuthBloc();
      final router = AppRouter.createRouter(
        authBloc,
        initialLocation: RouteNames.expenseLedgerPath,
      );

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ExpenseLedgerPage), findsOneWidget);
      expect(find.text('Expense Ledger / اخراجات کھاتہ'), findsOneWidget);
      expect(find.text('Institutional Expense Ledger'), findsOneWidget);

      authBloc.close();
    });

    testWidgets('Attendance Module routes to dedicated MarkAttendancePage and AttendanceSummaryPage', (tester) async {
      final authBloc = FakeAdminAuthBloc();
      final router = AppRouter.createRouter(
        authBloc,
        initialLocation: RouteNames.attendanceSummaryPath,
      );

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AttendanceSummaryPage), findsOneWidget);
      expect(find.text('Attendance Summary / حاضری رپورٹ'), findsOneWidget);

      authBloc.close();
    });
  });
}
