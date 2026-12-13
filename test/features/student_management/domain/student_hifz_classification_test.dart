import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/core/router/app_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import '../../../helpers/fake_auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/pages/student_admission_page.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/pages/student_list_page.dart';

class FakeAdminAuthBloc extends AuthBloc {
  FakeAdminAuthBloc()
      : super(
          repository: AuthRepositoryImpl(
            remoteDataSource: FakeAuthRemoteDataSource(),
          ),
        ) {
    emit(
      const AuthenticatedState(
        UserProfile(
          id: 'admin_1',
          fullName: 'Admin Nasir',
          email: 'admin@faizulkitab.edu.pk',
          role: UserRole.admin,
        ),
      ),
    );
  }
}

void main() {
  group('Student Hifz Department Classification Tests', () {
    test(
        'StudentModel.fromJson correctly identifies Hifz student even if is_hifz_student is false',
        () {
      final huzaifaJson = {
        'id': 'std-huzaifa-010',
        'full_name': 'huzaifa',
        'father_name': 'nasir',
        'roll_number': '010',
        'grade_or_department': 'hifz',
        'is_hifz_student': false,
        'is_active': true,
        'guardian_phone': '03001234567',
        'admission_date': '2026-11-20T10:00:00Z',
      };

      final student = StudentModel.fromJson(huzaifaJson);

      expect(student.fullName, equals('huzaifa'));
      expect(student.gradeOrDepartment, equals('hifz'));
      // Must be classified as Hifz student due to gradeOrDepartment
      expect(student.isHifzStudent, isTrue);

      // Verify toSupabaseJson propagates is_hifz_student = true
      final supabaseMap = student.toSupabaseJson();
      expect(supabaseMap['is_hifz_student'], isTrue);
    });

    testWidgets(
        'StudentAdmissionPage auto-syncs isHifz switch when department contains Hifz',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: StudentAdmissionPage(),
        ),
      );
      await tester.pumpAndSettle();

      final switchFinder = find.byType(SwitchListTile);
      expect(switchFinder, findsOneWidget);
      var switchWidget = tester.widget<SwitchListTile>(switchFinder);
      expect(switchWidget.value, isFalse);

      // Enter 'Hifz' in Department text field
      final deptField = find.widgetWithText(TextFormField, 'Department');
      expect(deptField, findsOneWidget);
      await tester.enterText(deptField, 'hifz');
      await tester.pumpAndSettle();

      // Switch must auto-sync to true
      switchWidget = tester.widget<SwitchListTile>(switchFinder);
      expect(switchWidget.value, isTrue);
    });

    testWidgets(
        'StudentListPage shows student in Hifz Department when selected',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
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
  });
}
