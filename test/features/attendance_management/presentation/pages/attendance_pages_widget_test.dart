import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/repositories/attendance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/pages/mark_attendance_page.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/pages/attendance_summary_page.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/widgets/attendance_tile_widget.dart';

void main() {
  Widget createTestWidget(Widget child) {
    return MaterialApp(
      home: child,
    );
  }

  group('MarkAttendancePage Widget Tests', () {
    testWidgets('renders search, department, chips, roster and save button',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = AttendanceRepositoryImpl(
        localDataSource: AttendanceLocalDataSourceImpl(initialRecords: [
          AttendanceRecordModel(
            id: 'att_1',
            personId: 'std_1',
            name: 'Muhammad Ali',
            rollOrEmployeeNumber: 'FK-2026-001',
            type: 'student',
            date: DateTime.now(),
            status: AttendanceStatus.present,
            departmentOrGrade: 'Hifz Department',
          ),
          AttendanceRecordModel(
            id: 'att_2',
            personId: 'std_2',
            name: 'Usman Ghani',
            rollOrEmployeeNumber: 'FK-2026-002',
            type: 'student',
            date: DateTime.now(),
            status: AttendanceStatus.absent,
            departmentOrGrade: 'Dars-e-Nizami',
          ),
        ]),
      );

      await tester
          .pumpWidget(createTestWidget(MarkAttendancePage(repository: repo)));
      await tester.pumpAndSettle();

      // Check header and controls
      expect(find.text('Mark Daily Attendance / حاضری اندراج'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('All / تمام'), findsOneWidget);
      expect(find.text('Present / حاضر'), findsOneWidget);
      expect(find.text('Absent / غیر حاضر'), findsOneWidget);

      // Check roster tiles
      expect(find.byType(AttendanceTileWidget), findsWidgets);

      // Check save button
      expect(find.text('Save Attendance Roster / محفوظ کریں'), findsOneWidget);
    });

    testWidgets('allows searching and toggling status in AttendanceTileWidget',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = AttendanceRepositoryImpl(
        localDataSource: AttendanceLocalDataSourceImpl(initialRecords: [
          AttendanceRecordModel(
            id: 'att_1',
            personId: 'std_1',
            name: 'Muhammad Ali',
            rollOrEmployeeNumber: 'FK-2026-001',
            type: 'student',
            date: DateTime.now(),
            status: AttendanceStatus.present,
            departmentOrGrade: 'Hifz Department',
          ),
          AttendanceRecordModel(
            id: 'att_2',
            personId: 'std_2',
            name: 'Usman Ghani',
            rollOrEmployeeNumber: 'FK-2026-002',
            type: 'student',
            date: DateTime.now(),
            status: AttendanceStatus.absent,
            departmentOrGrade: 'Dars-e-Nizami',
          ),
        ]),
      );

      await tester
          .pumpWidget(createTestWidget(MarkAttendancePage(repository: repo)));
      await tester.pumpAndSettle();

      // Type in search box
      final searchField = find.byType(TextField);
      await tester.enterText(searchField, 'Ali');
      await tester.pumpAndSettle();

      // Should show filtered person
      expect(find.text('Muhammad Ali'), findsOneWidget);

      // Tap Absent pill
      final absentPill = find.widgetWithText(InkWell, 'Absent').first;
      await tester.tap(absentPill);
      await tester.pumpAndSettle();

      // Save attendance
      final saveBtn = find.text('Save Attendance Roster / محفوظ کریں');
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Daily attendance saved successfully!'), findsOneWidget);
    });
  });

  group('AttendanceSummaryPage Widget Tests', () {
    testWidgets(
        'renders portal header, stats bar, shortcut grid, and status card',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = AttendanceRepositoryImpl(
        localDataSource: AttendanceLocalDataSourceImpl(initialRecords: [
          AttendanceRecordModel(
            id: 'att_1',
            personId: 'std_1',
            name: 'Muhammad Ali',
            rollOrEmployeeNumber: 'FK-2026-001',
            type: 'student',
            date: DateTime.now(),
            status: AttendanceStatus.present,
            departmentOrGrade: 'Hifz Department',
          ),
          AttendanceRecordModel(
            id: 'att_2',
            personId: 'std_2',
            name: 'Usman Ghani',
            rollOrEmployeeNumber: 'FK-2026-002',
            type: 'student',
            date: DateTime.now(),
            status: AttendanceStatus.absent,
            departmentOrGrade: 'Dars-e-Nizami',
          ),
        ]),
      );

      await tester.pumpWidget(
          createTestWidget(AttendanceSummaryPage(repository: repo)));
      await tester.pumpAndSettle();

      expect(find.text('Attendance Management Hub'), findsOneWidget);
      expect(find.text('Total Tracked'), findsOneWidget);
      expect(find.text('Overall Attendance Rate'), findsOneWidget);
      expect(
          find.text('Daily Attendance Status / یومیہ خلاصہ'), findsOneWidget);
      expect(find.text('Present (حاضر)'), findsOneWidget);
      expect(find.text('Absent (غیر حاضر)'), findsOneWidget);
    });
  });
}
