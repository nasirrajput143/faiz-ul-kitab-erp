import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/core/router/app_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/features/academic_results/presentation/pages/academic_performance_page.dart';
import 'package:faiz_ul_kitab/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';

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
          fullName: 'Nasir Rajput',
          email: 'nasirrajput1987@gmail.com',
          role: UserRole.admin,
        ),
      ),
    );
  }
}

void main() {
  group('Full Performance Report Student Isolation Tests', () {
    test('getStudentByEmail returns null for unrecognized admin email instead of Muhammad Ali', () async {
      final ds = StudentRemoteDataSourceImpl();
      final result = await ds.getStudentByEmail('nasirrajput1987@gmail.com');
      expect(result, isNull);
    });

    testWidgets('Opening Huzaifa Performance Report shows only Huzaifa and No Records Available', (tester) async {
      final huzaifa = StudentModel(
        id: 'uuid-huzaifa-010',
        rollNumber: '010',
        fullName: 'huzaifa',
        fatherName: 'nasir',
        gradeOrDepartment: 'hifz',
        isHifzStudent: true,
        guardianPhone: '03001234567',
        admissionDate: DateTime(2026, 11, 20),
        isActive: true,
      );

      final authBloc = FakeAdminAuthBloc();

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            home: AcademicPerformancePage(
              studentId: huzaifa.id,
              initialStudent: huzaifa,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Must show Huzaifa's header and empty state, never Muhammad Ali or 96%
      expect(find.text('huzaifa (010)'), findsOneWidget);
      expect(find.text('Muhammad Ali'), findsNothing);
      expect(find.text('FK-2026-001'), findsNothing);
      expect(find.text('Score: 96.0%'), findsNothing);
      expect(find.text('94.5%'), findsNothing);
      expect(find.text('Para 14 (Sabqi Revision)'), findsNothing);
      expect(find.text('N/A'), findsOneWidget);
      expect(find.text('No Records Available'), findsOneWidget);
      expect(find.text('No examination records available.'), findsOneWidget);

      authBloc.close();
    });

    testWidgets('Opening Muhammad Ali Performance Report via AppRouter shows Muhammad Ali data', (tester) async {
      final authBloc = FakeAdminAuthBloc();
      final router = AppRouter.createRouter(
        authBloc,
        initialLocation: '${RouteNames.academicPerformancePath}?studentId=std_rem_1',
      );

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AcademicPerformancePage), findsOneWidget);
      expect(find.text('Muhammad Ali (FK-2026-001)'), findsOneWidget);
      expect(find.text('huzaifa (010)'), findsNothing);

      authBloc.close();
    });
  });
}
