import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/person_avatar.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/structure_management/data/datasources/structure_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/structure_management/data/models/structure_models.dart';
import 'package:faiz_ul_kitab/features/structure_management/domain/entities/structure.dart';
import 'package:faiz_ul_kitab/features/structure_management/presentation/pages/structure_management_page.dart';
import 'package:faiz_ul_kitab/features/structure_management/presentation/widgets/class_section_picker.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';

PromotionCandidate candidate(String id, String roll) => PromotionCandidate(
      studentId: id,
      studentName: 'Student $id',
      currentRollNumber: roll,
    );

class FakeStructureDataSource implements StructureRemoteDataSource {
  final StructureSnapshot snapshot;
  final Object? loadError;

  FakeStructureDataSource(
      {this.snapshot = const StructureSnapshot(), this.loadError});

  @override
  Future<StructureSnapshot> loadStructure() async {
    if (loadError != null) throw loadError!;
    return snapshot;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} not faked');
}

void main() {
  group('promotion roll assignment', () {
    test('keeps roll when free in target', () {
      final result = assignPromotionRolls(
        candidates: [candidate('1', 'FK-104'), candidate('2', 'FK-105')],
        takenRollsInTarget: {'FK-201', 'FK-202'},
      );
      expect(result.map((a) => a.newRollNumber), ['FK-104', 'FK-105']);
      expect(result.every((a) => a.rollKept), isTrue);
    });

    test('reassigns next free roll when taken in target', () {
      final result = assignPromotionRolls(
        candidates: [candidate('1', 'FK-104')],
        takenRollsInTarget: {'FK-104', 'FK-110'},
      );
      // Above the highest FK- roll in the target, not just +1.
      expect(result.single.newRollNumber, 'FK-111');
      expect(result.single.rollKept, isFalse);
    });

    test('generated roll also avoids rolls taken anywhere', () {
      final result = assignPromotionRolls(
        candidates: [candidate('1', 'FK-104')],
        takenRollsInTarget: {'FK-104'},
        takenRollsEverywhere: {'FK-104', 'FK-105', 'FK-106'},
      );
      expect(result.single.newRollNumber, 'FK-107');
    });

    test('earlier candidate wins a contested roll', () {
      final result = assignPromotionRolls(
        candidates: [candidate('1', 'FK-104'), candidate('2', 'fk-104')],
        takenRollsInTarget: const {},
      );
      expect(result[0].newRollNumber, 'FK-104');
      expect(result[0].rollKept, isTrue);
      expect(result[1].rollKept, isFalse);
      expect(result[1].newRollNumber, 'fk-105'); // own prefix case kept
    });

    test('roll without trailing number gets a suffix', () {
      final result = assignPromotionRolls(
        candidates: [candidate('1', 'HIFZ-A')],
        takenRollsInTarget: {'HIFZ-A', 'HIFZ-A-2'},
      );
      expect(result.single.newRollNumber, 'HIFZ-A-3');
    });

    test('blank roll gets fresh numbering', () {
      final result = assignPromotionRolls(
        candidates: [candidate('1', ''), candidate('2', '  ')],
        takenRollsInTarget: {'1'},
      );
      expect(result.map((a) => a.newRollNumber), ['2', '3']);
      expect(result.every((a) => !a.rollKept), isTrue);
    });

    test('splitRollNumber splits prefix and number', () {
      expect(splitRollNumber('FK-104'), ('FK-', 104));
      expect(splitRollNumber('104'), ('', 104));
      expect(splitRollNumber('HIFZ-A'), ('HIFZ-A', null));
    });
  });

  group('class backfill mirror', () {
    test('distinct grade names collapse case/space-insensitively', () {
      final names = distinctClassNamesFromGrades([
        'Hifz',
        ' hifz ',
        'Nazra',
        '',
        null,
        'Dars-e-Nizami',
        'NAZRA',
      ]);
      expect(names, ['Dars-e-Nizami', 'Hifz', 'Nazra']);
    });
  });

  group('structure model parsing and payloads', () {
    test('parses rows tolerantly', () {
      final year = academicYearFromJson({
        'id': 'y1',
        'name': '1447-1448 AH',
        'start_date': '2025-07-01',
        'end_date': null,
        'is_current': true,
      });
      expect(year.isCurrent, isTrue);
      expect(year.startDate, DateTime(2025, 7, 1));
      expect(year.endDate, isNull);

      final schoolClass = schoolClassFromJson({
        'id': 'c1',
        'name': 'Hifz',
        'level_order': '2',
        'academic_year_id': '',
      });
      expect(schoolClass.levelOrder, 2);
      expect(schoolClass.academicYearId, isNull);

      final section = classSectionFromJson({
        'id': 's1',
        'class_id': 'c1',
        'name': 'A',
        'class_teacher_id': 't1',
        'capacity': 30,
      });
      expect(section.classTeacherId, 't1');
      expect(section.capacity, 30);

      final assignment = subjectAssignmentFromJson({
        'id': 'a1',
        'class_id': 'c1',
        'section_id': null,
        'subject_id': 'sub1',
        'teacher_id': 't1',
      });
      expect(assignment.sectionId, isNull);
    });

    test('payloads trim and null blanks', () {
      expect(
        schoolClassPayload(name: ' Hifz ', levelOrder: 2, academicYearId: ' '),
        {'name': 'Hifz', 'level_order': 2, 'academic_year_id': null},
      );
      expect(
        subjectPayload(name: 'Quran', code: ' '),
        {'name': 'Quran', 'code': null},
      );
      expect(
        subjectAssignmentPayload(
          classId: 'c1',
          sectionId: null,
          subjectId: 'sub1',
          teacherId: 't1',
        )['section_id'],
        isNull,
      );
    });

    test('snapshot helpers find current year and sections', () {
      const snapshot = StructureSnapshot(
        academicYears: [
          AcademicYear(id: 'y1', name: '1446', isCurrent: false),
          AcademicYear(id: 'y2', name: '1447', isCurrent: true),
        ],
        classes: [SchoolClass(id: 'c1', name: 'Hifz')],
        sections: [
          ClassSection(id: 's1', classId: 'c1', name: 'A'),
          ClassSection(id: 's2', classId: 'c2', name: 'B'),
        ],
      );
      expect(snapshot.currentYear?.id, 'y2');
      expect(snapshot.sectionsForClass('c1').single.id, 's1');
      expect(snapshot.classById('missing'), isNull);
    });
  });

  group('student/teacher Phase 6a profile fields', () {
    test('student parses and serialises new columns', () {
      final student = StudentModel.fromJson({
        'id': '11111111-1111-1111-1111-111111111111',
        'roll_number': 'FK-1',
        'full_name': 'Ali',
        'father_name': 'Ahmad',
        'grade_or_department': 'Hifz',
        'is_hifz_student': true,
        'guardian_phone': '03001234567',
        'admission_date': '2026-01-01',
        'is_active': true,
        'class_id': 'c1',
        'section_id': 's1',
        'date_of_birth': '2015-05-04',
        'gender': 'Male',
        'guardian_relation': 'Father',
        'photo_path': 'students/x.jpg',
      });
      expect(student.classId, 'c1');
      expect(student.dateOfBirth, DateTime(2015, 5, 4));
      expect(student.hasPhase6Details, isTrue);
      final payload = student.toSupabaseJson();
      expect(payload['class_id'], 'c1');
      expect(payload['date_of_birth'], '2015-05-04');
      expect(payload['b_form_number'], isNull);
      for (final column in studentPhase6Columns) {
        expect(payload.containsKey(column), isTrue, reason: column);
      }
    });

    test('pre-SQL student row parses with null profile fields', () {
      final student = StudentModel.fromJson({
        'id': 'x',
        'roll_number': 'FK-1',
        'full_name': 'Ali',
        'father_name': 'Ahmad',
        'grade_or_department': 'Hifz',
        'guardian_phone': '03001234567',
      });
      expect(student.classId, isNull);
      expect(student.photoPath, isNull);
      expect(student.hasPhase6Details, isFalse);
    });

    test('teacher parses salary as number or string', () {
      final teacher = TeacherModel.fromJson({
        'id': 't1',
        'name': 'Ustad',
        'salary_basic': '45000',
        'cnic': '35202-1234567-1',
      });
      expect(teacher.salaryBasic, 45000);
      expect(teacher.hasPhase6Details, isTrue);
      final payload = teacher.toSupabaseJson();
      for (final column in teacherPhase6Columns) {
        expect(payload.containsKey(column), isTrue, reason: column);
      }
    });
  });

  group('graceful missing-setup detection', () {
    test('missing table/column codes are setup-pending', () {
      for (final code in ['42P01', '42703', 'PGRST205', 'PGRST204']) {
        expect(
          isPhase6SetupMissing(
              PostgrestException(message: 'whatever', code: code)),
          isTrue,
          reason: code,
        );
      }
    });

    test('message fallback needs a Phase 6a object name', () {
      expect(
        isPhase6SetupMissing(Exception(
            "Could not find the table 'public.classes' in the schema cache")),
        isTrue,
      );
      expect(
        isPhase6SetupMissing(
            Exception('column students.photo_path does not exist')),
        isTrue,
      );
      expect(
        isPhase6SetupMissing(Exception('something does not exist')),
        isFalse,
      );
    });

    test('real failures are not setup-pending', () {
      expect(
        isPhase6SetupMissing(PostgrestException(
            message: 'permission denied for table classes', code: '42501')),
        isFalse,
      );
      expect(
        isPhase6SetupMissing(PostgrestException(
            message: 'duplicate key value violates unique constraint',
            code: '23505')),
        isFalse,
      );
      expect(isPhase6SetupMissing(null), isFalse);
    });

    test('photos bucket missing detection', () {
      expect(
        isPhotosBucketMissing(
            const StorageException('Bucket not found', statusCode: '404')),
        isTrue,
      );
      expect(
        isPhotosBucketMissing(const StorageException(
            'new row violates row-level security',
            statusCode: '403')),
        isFalse,
      );
    });

    test('setup exception carries Urdu message naming the SQL file', () {
      const e = Phase6SetupException();
      expect(e.urduMessage, contains('phase6a_structure.sql'));
      expect(e.englishMessage, contains('phase6a_structure.sql'));
      const photo = Phase6SetupException.photo();
      expect(photo.englishMessage, contains('photos'));
    });
  });

  group('validators', () {
    test('cnic optional but must be 13 digits when present', () {
      expect(cnicValidator(''), isNull);
      expect(cnicValidator(null), isNull);
      expect(cnicValidator('35202-1234567-1'), isNull);
      expect(cnicValidator('3520212345671'), isNull);
      expect(cnicValidator('12345'), isNotNull);
      expect(cnicValidator('', required: true), isNotNull);
    });

    test('optional amount allows empty, rejects negative', () {
      expect(optionalAmountValidator(''), isNull);
      expect(optionalAmountValidator('45,000'), isNull);
      expect(optionalAmountValidator('-5'), isNotNull);
      expect(optionalAmountValidator('abc'), isNotNull);
    });
  });

  group('widgets degrade gracefully', () {
    testWidgets('structure page shows Urdu setup state before SQL',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: StructureManagementPage(
            dataSource: FakeStructureDataSource(
              loadError: const Phase6SetupException(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('phase6a_structure.sql'), findsWidgets);
      expect(find.text('Retry / دوبارہ کوشش کریں'), findsOneWidget);
    });

    testWidgets('structure page lists classes read-only without manage role',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: StructureManagementPage(
            dataSource: FakeStructureDataSource(
              snapshot: const StructureSnapshot(
                classes: [SchoolClass(id: 'c1', name: 'Hifz', levelOrder: 1)],
                sections: [
                  ClassSection(id: 's1', classId: 'c1', name: 'A'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hifz'), findsOneWidget);
      // No AuthBloc in this harness -> not admin/principal -> no
      // manage actions, no promotion tab.
      expect(find.text('Add Class / کلاس شامل کریں'), findsNothing);
      expect(find.text('Promotion / ترقی'), findsNothing);
    });

    testWidgets('class picker reports unavailable before SQL', (tester) async {
      bool? available;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ClassSectionPicker(
              dataSource: FakeStructureDataSource(
                loadError: const Phase6SetupException(),
              ),
              showSetupNote: true,
              onChanged: (_) {},
              onAvailabilityChanged: (value) => available = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(available, isFalse);
      expect(find.textContaining('phase6a_structure.sql'), findsOneWidget);
    });

    testWidgets('avatar falls back to initials without a photo',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: PersonAvatar(name: 'Ali Ahmad')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('A'), findsOneWidget);
    });
  });
}
