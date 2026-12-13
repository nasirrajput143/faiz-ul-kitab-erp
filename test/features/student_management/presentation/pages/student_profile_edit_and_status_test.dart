import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/pages/student_profile_page.dart';

class FakeAuthBloc extends AuthBloc {
  FakeAuthBloc(UserRole role)
      : super(
          repository: AuthRepositoryImpl(
            remoteDataSource: AuthRemoteDataSourceImpl(),
          ),
        ) {
    emit(
      AuthenticatedState(
        UserProfile(
          id: 'user_1',
          fullName: 'Test User',
          email: 'test@faizulkitab.edu.pk',
          role: role,
        ),
      ),
    );
  }
}

class FakeStudentRemoteDataSource implements StudentRemoteDataSource {
  StudentModel storedStudent;
  int updateCalls = 0;

  FakeStudentRemoteDataSource(this.storedStudent);

  @override
  Future<void> addStudent(StudentModel student) async {
    storedStudent = student;
  }

  @override
  Future<StudentModel?> getStudentByEmail(String email) async => storedStudent;

  @override
  Future<StudentModel?> getStudentById(String id) async {
    if (storedStudent.id == id || storedStudent.rollNumber == id) {
      return storedStudent;
    }
    return null;
  }

  @override
  Future<StudentModel?> getStudentByUserId(String userId) async =>
      storedStudent;

  @override
  Future<List<StudentModel>> getStudents() async => [storedStudent];

  @override
  Future<StudentModel> updateStudent(StudentModel student) async {
    updateCalls++;
    storedStudent = student;
    return storedStudent;
  }
}

void main() {
  late StudentModel huzaifa;

  setUp(() {
    huzaifa = StudentModel(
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
  });

  group('Student Profile Edit & Active/Inactive Management Tests', () {
    testWidgets(
        'Admin can edit student basic info and preserve ID & admissionDate',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeDataSource = FakeStudentRemoteDataSource(huzaifa);
      final authBloc = FakeAuthBloc(UserRole.admin);

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            home: StudentProfilePage(
              studentId: huzaifa.id,
              initialStudent: huzaifa,
              studentDataSource: fakeDataSource,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Edit Student & Set Inactive buttons are visible
      expect(find.text('Edit Student'), findsOneWidget);
      expect(find.text('Set Inactive'), findsOneWidget);

      // Open Edit dialog
      await tester.tap(find.text('Edit Student'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Student / طالب علم میں ترمیم'), findsOneWidget);

      // Update Full Name & Guardian Phone
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full Name'),
        'Huzaifa Nasir',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Guardian Phone'),
        '03217654321',
      );

      // Save Changes
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(fakeDataSource.updateCalls, equals(1));
      expect(fakeDataSource.storedStudent.id, equals('uuid-huzaifa-010'));
      expect(fakeDataSource.storedStudent.admissionDate,
          equals(DateTime(2026, 11, 20)));
      expect(fakeDataSource.storedStudent.fullName, equals('Huzaifa Nasir'));
      expect(fakeDataSource.storedStudent.guardianPhone, equals('03217654321'));
      expect(fakeDataSource.storedStudent.isHifzStudent, isTrue);

      // Updated name & phone visible in profile
      expect(find.text('Huzaifa Nasir'), findsWidgets);
      expect(find.text('Phone: 03217654321'), findsOneWidget);

      authBloc.close();
    });

    testWidgets(
        'Admin can toggle Active -> Inactive -> Active with confirmation',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeDataSource = FakeStudentRemoteDataSource(huzaifa);
      final authBloc = FakeAuthBloc(UserRole.admin);

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            home: StudentProfilePage(
              studentId: huzaifa.id,
              initialStudent: huzaifa,
              studentDataSource: fakeDataSource,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Tap Set Inactive -> Cancel first
      await tester.tap(find.text('Set Inactive'));
      await tester.pumpAndSettle();
      expect(find.text('Change Status to INACTIVE?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(fakeDataSource.updateCalls, equals(0));
      expect(fakeDataSource.storedStudent.isActive, isTrue);

      // 2. Tap Set Inactive -> Confirm
      await tester.tap(find.text('Set Inactive'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark INACTIVE'));
      await tester.pumpAndSettle();

      expect(fakeDataSource.updateCalls, equals(1));
      expect(fakeDataSource.storedStudent.isActive, isFalse);
      expect(find.text('INACTIVE / غیرفعال'), findsOneWidget);
      expect(find.text('Set Active'), findsOneWidget);

      // 3. Tap Set Active -> Confirm
      await tester.tap(find.text('Set Active'));
      await tester.pumpAndSettle();
      expect(find.text('Change Status to ACTIVE?'), findsOneWidget);
      await tester.tap(find.text('Mark ACTIVE'));
      await tester.pumpAndSettle();

      expect(fakeDataSource.updateCalls, equals(2));
      expect(fakeDataSource.storedStudent.isActive, isTrue);
      expect(find.text('ACTIVE / فعال'), findsOneWidget);
      expect(find.text('Set Inactive'), findsOneWidget);

      authBloc.close();
    });

    testWidgets(
        'Unauthorized roles (student/teacher) cannot see Edit or Status controls',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeDataSource = FakeStudentRemoteDataSource(huzaifa);
      final authBloc = FakeAuthBloc(UserRole.teacher);

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            home: StudentProfilePage(
              studentId: huzaifa.id,
              initialStudent: huzaifa,
              studentDataSource: fakeDataSource,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit Student'), findsNothing);
      expect(find.text('Set Inactive'), findsNothing);
      expect(find.text('Set Active'), findsNothing);

      authBloc.close();
    });
  });
}
