import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/features/account_management/domain/entities/parent_link.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

/// Phase 3 (parent multi-child links + Hifz remarks): pure-logic tests
/// only — no live database. Covers parent-link payload building,
/// missing-table / missing-column error detection (the graceful
/// pre-SQL behaviour), the parent-portal child-resolution fallback,
/// and the Hifz remarks payload.
void main() {
  group('buildParentLinkPayloads', () {
    test('builds one row per child, preserving order', () {
      final payloads = buildParentLinkPayloads(
        parentUserId: 'parent-1',
        studentIds: ['child-a', 'child-b', 'child-c'],
      );
      expect(payloads, [
        {'parent_user_id': 'parent-1', 'student_id': 'child-a'},
        {'parent_user_id': 'parent-1', 'student_id': 'child-b'},
        {'parent_user_id': 'parent-1', 'student_id': 'child-c'},
      ]);
    });

    test('drops blanks and duplicates, trims ids', () {
      final payloads = buildParentLinkPayloads(
        parentUserId: ' parent-1 ',
        studentIds: [' child-a ', '', 'child-a', '  ', 'child-b'],
      );
      expect(payloads.length, 2);
      expect(payloads[0]['parent_user_id'], 'parent-1');
      expect(payloads[0]['student_id'], 'child-a');
      expect(payloads[1]['student_id'], 'child-b');
    });

    test('includes relation only when non-blank', () {
      expect(
        buildParentLinkPayloads(
          parentUserId: 'p',
          studentIds: ['a'],
          relation: ' Father ',
        ).single['relation'],
        'Father',
      );
      expect(
        buildParentLinkPayloads(
          parentUserId: 'p',
          studentIds: ['a'],
          relation: '   ',
        ).single.containsKey('relation'),
        isFalse,
      );
      expect(
        buildParentLinkPayloads(parentUserId: 'p', studentIds: const []),
        isEmpty,
      );
    });
  });

  group('isParentLinksTableMissing', () {
    test('detects Postgres 42P01 and PostgREST PGRST205 codes', () {
      expect(
        isParentLinksTableMissing(const PostgrestException(
          message: 'relation "public.parent_links" does not exist',
          code: '42P01',
        )),
        isTrue,
      );
      expect(
        isParentLinksTableMissing(const PostgrestException(
          message:
              "Could not find the table 'public.parent_links' in the schema cache",
          code: 'PGRST205',
        )),
        isTrue,
      );
    });

    test('detects missing-table messages without a code', () {
      expect(
        isParentLinksTableMissing(
            Exception('relation "public.parent_links" does not exist')),
        isTrue,
      );
      expect(
        isParentLinksTableMissing(
            "Could not find the table 'public.parent_links' in the schema cache"),
        isTrue,
      );
    });

    test('does not misclassify RLS or unrelated errors', () {
      expect(
        isParentLinksTableMissing(const PostgrestException(
          message:
              'new row violates row-level security policy for table "parent_links"',
          code: '42501',
        )),
        isFalse,
      );
      expect(
        isParentLinksTableMissing(
            Exception('duplicate key value violates unique constraint')),
        isFalse,
      );
      expect(isParentLinksTableMissing(null), isFalse);
    });

    test('setup message names the SQL file to run', () {
      expect(parentLinksMissingMessage,
          contains('supabase/phase3_parent_links.sql'));
    });
  });

  group('resolveParentChildIds (parent portal fallback)', () {
    test('parent_links children win when present', () {
      expect(
        resolveParentChildIds(
          linkedStudentIds: ['a', 'b'],
          legacyStudentIds: ['legacy'],
          parentLinksTableMissing: false,
        ),
        ['a', 'b'],
      );
    });

    test('falls back to legacy students.user_id when no links', () {
      expect(
        resolveParentChildIds(
          linkedStudentIds: const [],
          legacyStudentIds: ['legacy'],
          parentLinksTableMissing: false,
        ),
        ['legacy'],
      );
    });

    test('falls back to legacy when the table is missing', () {
      expect(
        resolveParentChildIds(
          linkedStudentIds: const [],
          legacyStudentIds: ['legacy'],
          parentLinksTableMissing: true,
        ),
        ['legacy'],
      );
    });

    test('no links anywhere means no children; blanks/dupes dropped', () {
      expect(
        resolveParentChildIds(
          linkedStudentIds: const [],
          legacyStudentIds: const [],
          parentLinksTableMissing: false,
        ),
        isEmpty,
      );
      expect(
        resolveParentChildIds(
          linkedStudentIds: [' a ', 'a', '', 'b'],
          legacyStudentIds: const [],
          parentLinksTableMissing: false,
        ),
        ['a', 'b'],
      );
    });
  });

  group('Hifz teacher remarks (Phase 3)', () {
    HifzRecordModel record({String remarks = 'Excellent revision.'}) {
      return HifzRecordModel(
        id: '123e4567-e89b-12d3-a456-426614174000',
        studentId: '123e4567-e89b-12d3-a456-426614174001',
        studentName: 'Test Student',
        rollNumber: 'FK-101',
        currentPara: 12,
        sabaq: 'Para 12',
        sabqi: 'Para 11',
        manzil: 'Para 1 - 5',
        grade: HifzGrade.mumtaz,
        recordDate: DateTime(2026, 12, 14),
        teacherRemarks: remarks,
      );
    }

    test('toSupabaseJson includes teacher_remarks', () {
      final json = record().toSupabaseJson();
      expect(json['teacher_remarks'], 'Excellent revision.');
      // Columns the live table still does not have stay omitted.
      expect(json.containsKey('is_completed_hafiz'), isFalse);
      expect(json.containsKey('total_paras_completed'), isFalse);
    });

    test('fromJson reads teacher_remarks back', () {
      final parsed = HifzRecordModel.fromJson(const {
        'id': '123e4567-e89b-12d3-a456-426614174000',
        'student_name': 'Test Student',
        'roll_number': 'FK-101',
        'current_para': 12,
        'record_date': '2026-12-14',
        'teacher_remarks': 'Keep it up.',
      });
      expect(parsed.teacherRemarks, 'Keep it up.');
    });

    test('missing-column detection: 42703 / PGRST204 / message', () {
      expect(
        isTeacherRemarksColumnMissing(const PostgrestException(
          message: 'column hifz_records.teacher_remarks does not exist',
          code: '42703',
        )),
        isTrue,
      );
      expect(
        isTeacherRemarksColumnMissing(const PostgrestException(
          message:
              "Could not find the 'teacher_remarks' column of 'hifz_records' in the schema cache",
          code: 'PGRST204',
        )),
        isTrue,
      );
      expect(
        isTeacherRemarksColumnMissing(Exception(
            "Could not find the 'teacher_remarks' column in the schema cache")),
        isTrue,
      );
    });

    test('missing-column detection does not misclassify other errors', () {
      expect(
        isTeacherRemarksColumnMissing(const PostgrestException(
          message:
              'new row violates row-level security policy for table "hifz_records"',
          code: '42501',
        )),
        isFalse,
      );
      expect(isTeacherRemarksColumnMissing(null), isFalse);
      expect(
        isTeacherRemarksColumnMissing(
            Exception('teacher_remarks value too long')),
        isFalse,
      );
    });

    test('remarks-not-saved notice names the Phase 3 SQL', () {
      expect(const HifzRemarksNotSavedException().message,
          contains('supabase/phase3_parent_links.sql'));
    });
  });
}
