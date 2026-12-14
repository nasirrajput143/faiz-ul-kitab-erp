import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/features/admissions/domain/admission_logic.dart';
import 'package:faiz_ul_kitab/features/documents/domain/document_logic.dart';

DocumentRecord doc(String docType, {String id = 'd1'}) => DocumentRecord(
      id: id,
      ownerType: 'student',
      ownerId: 'student-1',
      docType: docType,
      title: '',
      storagePath: 'students/student-1/$docType.jpg',
      fileName: '$docType.jpg',
    );

AdmissionApplication app(
  String id, {
  String status = 'inquiry',
  int? waitlistPosition,
  DateTime? appliedAt,
  DateTime? createdAt,
  String? convertedStudentId,
  String name = 'Applicant',
}) =>
    AdmissionApplication(
      id: id,
      applicantName: name,
      fatherName: 'Father',
      guardianPhone: '0300-1234567',
      desiredClassId: 'class-1',
      desiredClassText: 'Hifz 1',
      dateOfBirth: DateTime(2016, 5, 4),
      previousSchool: 'Old Madrasa',
      status: status,
      waitlistPosition: waitlistPosition,
      appliedAt: appliedAt,
      createdAt: createdAt,
      convertedStudentId: convertedStudentId,
    );

void main() {
  group('Phase 8B document checklist', () {
    test('empty file list means everything is missing', () {
      final checklist = buildStudentChecklist(const []);
      expect(checklist.totalCount, 4);
      expect(checklist.presentCount, 0);
      expect(checklist.isComplete, isFalse);
      expect(checklist.progressLabel, '0/4');
      expect(
        checklist.missingTypes.map((t) => t.value),
        ['b_form', 'guardian_cnic', 'previous_result', 'photo_id'],
      );
    });

    test('present types tick off, others stay missing', () {
      final checklist = buildStudentChecklist([
        doc('b_form'),
        doc('photo_id', id: 'd2'),
        doc('other', id: 'd3'),
      ]);
      expect(checklist.presentCount, 2);
      expect(checklist.isComplete, isFalse);
      expect(
        checklist.missingTypes.map((t) => t.value),
        ['guardian_cnic', 'previous_result'],
      );
    });

    test('aliases and messy spellings still count as present', () {
      final checklist = buildStudentChecklist([
        doc('B Form'),
        doc('father-cnic', id: 'd2'),
        doc('result_card', id: 'd3'),
        doc('photo', id: 'd4'),
      ]);
      expect(checklist.isComplete, isTrue);
      expect(checklist.progressLabel, '4/4');
    });

    test('duplicate uploads of one type count once, keep both records', () {
      final checklist = buildStudentChecklist([
        doc('b_form'),
        doc('b_form', id: 'd2'),
      ]);
      expect(checklist.presentCount, 1);
      final bForm = checklist.items.firstWhere((i) => i.type.value == 'b_form');
      expect(bForm.documents, hasLength(2));
    });

    test('normalizeDocType folds case, spaces and hyphens', () {
      expect(normalizeDocType(' Guardian CNIC '), 'guardian_cnic');
      expect(normalizeDocType('bform'), 'b_form');
      expect(normalizeDocType('previous-result'), 'previous_result');
      expect(normalizeDocType('other'), 'other');
    });
  });

  group('Phase 8B upload helpers', () {
    test('supported files and mime types', () {
      expect(isSupportedDocumentFile('bform.PDF'), isTrue);
      expect(isSupportedDocumentFile('scan.jpg'), isTrue);
      expect(isSupportedDocumentFile('scan.png'), isTrue);
      expect(isSupportedDocumentFile('video.mp4'), isFalse);
      expect(isSupportedDocumentFile('noextension'), isFalse);
      expect(mimeTypeForFile('a.pdf'), 'application/pdf');
      expect(mimeTypeForFile('a.jpeg'), 'image/jpeg');
      expect(mimeTypeForFile('a.png'), 'image/png');
    });

    test('storage path is unique, foldered and key-safe', () {
      final path = documentStoragePath(
        ownerType: 'student',
        ownerId: 'abc-123',
        docType: 'B Form',
        fileName: 'میری فائل (1).PDF',
        now: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
      expect(path, startsWith('students/abc-123/b_form-1700000000000-'));
      expect(path, endsWith('.pdf'));
      expect(path.contains(' '), isFalse);

      final teacherPath = documentStoragePath(
        ownerType: 'teacher',
        ownerId: 't-1',
        docType: 'cnic',
        fileName: 'CNIC Front.jpg',
        now: DateTime.fromMillisecondsSinceEpoch(1),
      );
      expect(teacherPath, 'teachers/t-1/cnic-1-cnic-front.jpg');
    });

    test('file size formatting', () {
      expect(formatFileSize(null), '');
      expect(formatFileSize(512), '512 B');
      expect(formatFileSize(248 * 1024), '248 KB');
      expect(formatFileSize(1400 * 1024), '1.4 MB');
    });

    test('setup detection names only Phase 8 document objects', () {
      expect(
        isPhase8DocumentsSetupMissing(const PostgrestException(
          message: "Could not find the table 'public.documents' in the "
              'schema cache',
          code: 'PGRST205',
        )),
        isTrue,
      );
      expect(
        isPhase8DocumentsSetupMissing(
            const StorageException('Bucket not found', statusCode: '404')),
        isTrue,
      );
      // A missing Phase 6a table must keep naming its own SQL file.
      expect(
        isPhase8DocumentsSetupMissing(const PostgrestException(
          message: "Could not find the table 'public.classes' in the "
              'schema cache',
          code: 'PGRST205',
        )),
        isFalse,
      );
      // RLS denial is not a setup problem.
      expect(
        isPhase8DocumentsSetupMissing(const PostgrestException(
          message: 'new row violates row-level security policy for '
              'table "documents"',
          code: '42501',
        )),
        isFalse,
      );
    });
  });

  group('Phase 8C next free roll', () {
    test('empty class and empty madrasa starts at 1', () {
      expect(nextFreeRoll(classRolls: const [], allRolls: const []), '1');
    });

    test('one past the highest roll in the class', () {
      expect(
        nextFreeRoll(
          classRolls: ['1', '2', '4'],
          allRolls: ['1', '2', '3', '4'],
        ),
        '5',
      );
    });

    test('global collision walks up past other classes', () {
      expect(
        nextFreeRoll(
          classRolls: ['1', '2'],
          allRolls: ['1', '2', '3', '4'],
        ),
        '5',
      );
    });

    test('prefix shape follows the class', () {
      expect(
        nextFreeRoll(
          classRolls: ['FK-10', 'FK-11', 'FK-9'],
          allRolls: ['FK-9', 'FK-10', 'FK-11', 'FK-12'],
        ),
        'FK-13',
      );
    });

    test('non-numeric rolls are ignored for numbering but still taken', () {
      expect(
        nextFreeRoll(
          classRolls: ['A', 'B'],
          allRolls: ['A', 'B', '1', '2'],
        ),
        '3',
      );
    });

    test('splitRollNumber', () {
      expect(splitRollNumber('FK-12'), ('FK-', 12));
      expect(splitRollNumber('12'), ('', 12));
      expect(splitRollNumber('A'), ('A', null));
    });
  });

  group('Phase 8C convert logic', () {
    test('only accepted and unconverted applications can convert', () {
      expect(app('1', status: 'accepted').canConvert, isTrue);
      expect(app('2', status: 'applied').canConvert, isFalse);
      expect(app('3', status: 'waitlisted').canConvert, isFalse);
      expect(
        app('4', status: 'accepted', convertedStudentId: 's-1').canConvert,
        isFalse,
      );
    });

    test('student payload is prefilled from the application', () {
      final payload = studentPayloadFromApplication(
        app('1', status: 'accepted'),
        rollNumber: ' 17 ',
        classId: 'class-1',
        className: 'Hifz 1',
        admissionDate: DateTime(2026, 12, 14),
      );
      expect(payload['roll_number'], '17');
      expect(payload['full_name'], 'Applicant');
      expect(payload['father_name'], 'Father');
      expect(payload['guardian_phone'], '0300-1234567');
      expect(payload['grade_or_department'], 'Hifz 1');
      expect(payload['class_id'], 'class-1');
      expect(payload['date_of_birth'], '2016-05-04');
      expect(payload['previous_school'], 'Old Madrasa');
      expect(payload['is_active'], isTrue);
      expect(payload['is_hifz_student'], isTrue);
    });

    test('payload falls back to desired class text without a class link', () {
      final payload = studentPayloadFromApplication(
        app('1', status: 'accepted'),
        rollNumber: '3',
        classId: null,
        className: '',
        admissionDate: DateTime(2026, 12, 14),
      );
      expect(payload['grade_or_department'], 'Hifz 1');
      expect(payload['class_id'], isNull);
    });
  });

  group('Phase 8C status moves and waitlist', () {
    test('allowed next statuses follow the pipeline', () {
      expect(allowedNextStatuses('inquiry'), contains('applied'));
      expect(allowedNextStatuses('interview'), contains('accepted'));
      expect(allowedNextStatuses('waitlisted'), contains('accepted'));
      expect(allowedNextStatuses('rejected'), contains('applied'));
      expect(allowedNextStatuses('inquiry'), isNot(contains('accepted')));
    });

    test('decided/applied stamps and waitlist position fields', () {
      final now = DateTime(2026, 12, 14, 10);
      final accepted = statusUpdateFields(
          app('1', status: 'interview'), 'accepted',
          now: now);
      expect(accepted['status'], 'accepted');
      expect(accepted['decided_at'], now.toIso8601String());
      expect(accepted['waitlist_position'], isNull);
      expect(accepted['applied_at'], now.toIso8601String());

      final waitlisted = statusUpdateFields(
          app('1', status: 'applied'), 'waitlisted',
          now: now, nextWaitlistPosition: 4);
      expect(waitlisted['waitlist_position'], 4);
      expect(waitlisted['decided_at'], isNull);

      // applied_at is stamped once and then kept.
      final already = statusUpdateFields(
        app('1', status: 'applied', appliedAt: DateTime(2026, 1, 1)),
        'test',
        now: now,
      );
      expect(already.containsKey('applied_at'), isFalse);
    });

    test('waitlist order: position, then oldest, gaps renumbered', () {
      final applications = [
        app('b',
            status: 'waitlisted',
            waitlistPosition: 5,
            appliedAt: DateTime(2026, 1, 2)),
        app('a',
            status: 'waitlisted',
            waitlistPosition: 2,
            appliedAt: DateTime(2026, 1, 3)),
        app('c', status: 'waitlisted', appliedAt: DateTime(2026, 1, 1)),
        app('x', status: 'accepted'),
      ];
      expect(sortedWaitlist(applications).map((a) => a.id), ['a', 'b', 'c']);
      expect(
          renumberedWaitlistPositions(applications), {'a': 1, 'b': 2, 'c': 3});
    });

    test('moving in the waitlist swaps neighbours and stops at ends', () {
      final applications = [
        app('a', status: 'waitlisted', waitlistPosition: 1),
        app('b', status: 'waitlisted', waitlistPosition: 2),
        app('c', status: 'waitlisted', waitlistPosition: 3),
      ];
      expect(movedWaitlistOrder(applications, 'c', -1), ['a', 'c', 'b']);
      expect(movedWaitlistOrder(applications, 'a', 1), ['b', 'a', 'c']);
      expect(movedWaitlistOrder(applications, 'a', -1), ['a', 'b', 'c']);
      expect(movedWaitlistOrder(applications, 'missing', 1), ['a', 'b', 'c']);
    });

    test('grouping keeps pipeline order and omits empty stages', () {
      final groups = groupByStatus([
        app('1', status: 'accepted'),
        app('2', status: 'inquiry'),
        app('3', status: 'inquiry'),
      ]);
      expect(groups.keys, ['inquiry', 'accepted']);
      expect(groups['inquiry'], hasLength(2));
    });

    test('setup detection names only Phase 8 admission objects', () {
      expect(
        isPhase8AdmissionsSetupMissing(const PostgrestException(
          message: "Could not find the table "
              "'public.admission_applications' in the schema cache",
          code: 'PGRST205',
        )),
        isTrue,
      );
      expect(
        isPhase8AdmissionsSetupMissing(const PostgrestException(
          message: "Could not find the table 'public.documents' in the "
              'schema cache',
          code: 'PGRST205',
        )),
        isFalse,
      );
    });
  });
}
