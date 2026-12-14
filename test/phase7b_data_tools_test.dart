import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:faiz_ul_kitab/core/cache/offline_cache.dart';
import 'package:faiz_ul_kitab/core/pagination/pagination.dart';
import 'package:faiz_ul_kitab/features/data_tools/backup_export.dart';
import 'package:faiz_ul_kitab/features/data_tools/csv_import.dart';

void main() {
  group('CSV parser (RFC 4180)', () {
    test('plain rows, CRLF and LF endings', () {
      expect(parseCsv('a,b\r\n1,2\r\n3,4\n'), [
        ['a', 'b'],
        ['1', '2'],
        ['3', '4'],
      ]);
    });

    test('quoted fields with commas, doubled quotes, embedded newline', () {
      final rows = parseCsv('name,note\r\n"Ali, Muhammad","said ""salam"""\r\n'
          '"Multi\nLine",x');
      expect(rows, [
        ['name', 'note'],
        ['Ali, Muhammad', 'said "salam"'],
        ['Multi\nLine', 'x'],
      ]);
    });

    test('BOM character and BOM bytes are stripped', () {
      expect(parseCsv('\uFEFFa,b\n1,2').first, ['a', 'b']);
      final bytes = [0xEF, 0xBB, 0xBF, ...utf8.encode('نام,رول\nعلی,1')];
      expect(parseCsv(decodeCsvBytes(bytes)), [
        ['نام', 'رول'],
        ['علی', '1'],
      ]);
    });

    test('empty input and trailing blank lines', () {
      expect(parseCsv(''), isEmpty);
      expect(parseCsv('a,b\n1,2\n\n\n'), [
        ['a', 'b'],
        ['1', '2'],
      ]);
    });

    test('template CSVs round-trip through the parser', () {
      final student = parseCsv(studentImportTemplateCsv());
      expect(student.first, contains('roll_number'));
      expect(student[1].first, 'EXAMPLE-1');
      final teacher = parseCsv(teacherImportTemplateCsv());
      expect(teacher.first, contains('employee_id'));
      // Quoted comma in the example qualification survives.
      expect(teacher[1], contains('Hafiz, FA'));
    });
  });

  group('Header alias mapping', () {
    test('English variants map to canonical fields', () {
      final mapping = mapHeaders(
        ['Roll No', 'Student Name', 'Father_Name', 'Grade', 'Mobile'],
        ImportKind.students,
      );
      expect(mapping.isUsable, isTrue);
      expect(mapping.columnByField['roll_number'], 0);
      expect(mapping.columnByField['full_name'], 1);
      expect(mapping.columnByField['father_name'], 2);
      expect(mapping.columnByField['class_name'], 3);
      expect(mapping.columnByField['guardian_phone'], 4);
    });

    test('Urdu headers map to canonical fields', () {
      final mapping = mapHeaders(
        ['رول نمبر', 'نام', 'والد کا نام', 'کلاس', 'فون نمبر'],
        ImportKind.students,
      );
      expect(mapping.isUsable, isTrue);
      expect(
          mapping.columnByField.keys,
          containsAll([
            'roll_number',
            'full_name',
            'father_name',
            'class_name',
            'guardian_phone',
          ]));
    });

    test('teacher aliases incl. Urdu; unknown + missing reported', () {
      final mapping = mapHeaders(
        ['ملازم نمبر', 'نام', 'عہدہ', 'Favourite Colour'],
        ImportKind.teachers,
      );
      expect(mapping.isUsable, isTrue);
      expect(mapping.columnByField['employee_id'], 0);
      expect(mapping.columnByField['designation'], 2);
      expect(mapping.unknownHeaders, ['Favourite Colour']);

      final missing = mapHeaders(['name'], ImportKind.teachers);
      expect(missing.isUsable, isFalse);
      expect(missing.missingRequiredFields, ['employee_id']);
    });
  });

  group('Row validation + duplicates', () {
    const header = 'roll_number,full_name,father_name,class,guardian_phone';

    test('valid row passes; payload syncs grade text + class id', () {
      final preview = buildImportPreview(
        kind: ImportKind.students,
        parsed: parseCsv(
            '$header\nFK-1,Ali Ahmad,Muhammad Ahmad,Hifz A,0300-1234567'),
        knownClassNames: {'Hifz A'},
      );
      expect(preview.validCount, 1);
      expect(preview.errorCount, 0);
      final payload =
          studentImportPayload(preview.validRows.single, classId: 'c1');
      expect(payload['grade_or_department'], 'Hifz A');
      expect(payload['class_id'], 'c1');
      expect(payload['is_hifz_student'], isTrue); // class name implies Hifz
      expect(payload['is_active'], isTrue);
    });

    test('missing required, bad phone, bad date are row errors', () {
      final preview = buildImportPreview(
        kind: ImportKind.students,
        parsed: parseCsv('$header,admission_date\n'
            ',No Roll,Father,Class 1,0300-1234567,2026-04-01\n'
            'FK-2,Bad Phone,Father,Class 1,12345,2026-04-01\n'
            'FK-3,Bad Date,Father,Class 1,0300-1234567,31/02/2026'),
        knownClassNames: {'Class 1'},
      );
      expect(preview.validCount, 0);
      expect(preview.errorCount, 3);
      expect(preview.rows[0].errors.single.english, contains('roll_number'));
      expect(preview.rows[1].errors.single.english, contains('phone'));
      expect(preview.rows[2].errors.single.english, contains('date'));
      // Spreadsheet row numbers: header is row 1.
      expect(preview.rows.map((r) => r.rowNumber), [2, 3, 4]);
    });

    test('duplicate within file and against DB (case-insensitive)', () {
      final preview = buildImportPreview(
        kind: ImportKind.students,
        parsed: parseCsv('$header\n'
            'FK-1,Ali,Father,Class 1,\n'
            'fk-1,Ali Again,Father,Class 1,\n'
            'FK-9,Existing,Father,Class 1,'),
        existingKeys: {'fk-9'},
        knownClassNames: {'Class 1'},
      );
      expect(preview.validCount, 1);
      expect(preview.rows[1].errors.single.english,
          contains('Duplicate roll_number in file'));
      expect(preview.rows[2].errors.single.english, contains('already exists'));
    });

    test('unknown class: warning + collected when creating, error when off',
        () {
      final parsed = parseCsv('$header\nFK-1,Ali,Father,New Class,');
      final creating = buildImportPreview(
        kind: ImportKind.students,
        parsed: parsed,
        knownClassNames: {'Class 1'},
        createMissingClasses: true,
      );
      expect(creating.validCount, 1);
      expect(creating.newClassNames, ['New Class']);
      expect(creating.rows.single.warnings, isNotEmpty);

      final strict = buildImportPreview(
        kind: ImportKind.students,
        parsed: parsed,
        knownClassNames: {'Class 1'},
        createMissingClasses: false,
      );
      expect(strict.validCount, 0);
      expect(strict.rows.single.errors.single.english,
          contains('Class does not exist'));
    });

    test('teacher rows: duplicates, CNIC, status normalization', () {
      final preview = buildImportPreview(
        kind: ImportKind.teachers,
        parsed: parseCsv('employee_id,name,phone,status,cnic\n'
            'T-1,Ustadh Ali,0300-1234567,Active,35202-1234567-1\n'
            'T-1,Duplicate,0300-1234567,Active,\n'
            'T-2,Bad Cnic,0300-1234567,Inactive,123'),
      );
      expect(preview.validCount, 1);
      expect(preview.errorCount, 2);
      final payload = teacherImportPayload(preview.validRows.single);
      expect(payload['status'], 'Active');
      expect(payload['salary_basic'], isNull); // never imported
    });

    test('blank lines skipped and counted; empty file unusable', () {
      final preview = buildImportPreview(
        kind: ImportKind.teachers,
        parsed: parseCsv('employee_id,name\nT-1,Ali\n\nT-2,Bilal\n'),
      );
      expect(preview.validCount, 2);
      expect(preview.skippedEmptyRows, 1);

      final empty =
          buildImportPreview(kind: ImportKind.students, parsed: const []);
      expect(empty.mapping.isUsable, isFalse);
      expect(empty.rows, isEmpty);
    });

    test('date and bool parsing (EN + Urdu)', () {
      expect(parseImportDate('2026-04-01'), DateTime(2026, 4, 1));
      expect(parseImportDate('01/04/2026'), DateTime(2026, 4, 1));
      expect(parseImportDate('31/02/2026'), isNull);
      expect(parseImportDate('April 1 2026'), isNull);
      expect(parseImportBool('ہاں'), isTrue);
      expect(parseImportBool('نہیں'), isFalse);
      expect(parseImportBool('maybe'), isNull);
    });
  });

  group('Pagination math', () {
    test('range math and next/first', () {
      const first = PageRequest(pageSize: 50);
      expect(first.from, 0);
      expect(first.to, 49);
      final second = first.next();
      expect(second.page, 1);
      expect(second.from, 50);
      expect(second.to, 99);
      expect(second.first(), first);
    });

    test('hasMore with exact total', () {
      const request = PageRequest(pageSize: 50);
      expect(
        hasMoreAfterPage(
            request: request,
            fetchedCount: 50,
            loadedCount: 50,
            totalCount: 120),
        isTrue,
      );
      expect(
        hasMoreAfterPage(
            request: request.next().next(),
            fetchedCount: 20,
            loadedCount: 120,
            totalCount: 120),
        isFalse,
      );
      // Exact multiple: no phantom extra page when total is known.
      expect(
        hasMoreAfterPage(
            request: request,
            fetchedCount: 50,
            loadedCount: 50,
            totalCount: 50),
        isFalse,
      );
    });

    test('hasMore heuristic without total; PageResult.nextRequest', () {
      const request = PageRequest(pageSize: 2);
      const full =
          PageResult<int>(items: [1, 2], request: request, loadedCount: 2);
      expect(full.hasMore, isTrue);
      expect(full.nextRequest, request.next());
      final short = PageResult<int>(
          items: const [3], request: request.next(), loadedCount: 3);
      expect(short.hasMore, isFalse);
      expect(short.nextRequest, isNull);
    });

    test('search term sanitizing + or-condition building', () {
      expect(sanitizeSearchTerm('  Ali, (FK_1)% '), 'Ali FK 1');
      expect(sanitizeSearchTerm('%,()'), isEmpty);
      expect(
        orIlikeCondition(const ['full_name', 'roll_number'], 'ali'),
        'full_name.ilike.%ali%,roll_number.ilike.%ali%',
      );
    });
  });

  group('Offline cache', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('round-trip with savedAt and payload', () async {
      final cache = OfflineCache();
      final savedAt = DateTime(2026, 12, 14, 6, 0);
      final ok = await cache.save(
        'students.page1',
        {
          'students': [
            {'full_name': 'علی'}
          ],
          'totalMatching': 1
        },
        savedAt: savedAt,
      );
      expect(ok, isTrue);
      final entry = await cache.read('students.page1');
      expect(entry, isNotNull);
      expect(entry!.savedAt, savedAt);
      final payload = entry.payload as Map;
      expect(payload['totalMatching'], 1);
      expect((payload['students'] as List).single['full_name'], 'علی');
    });

    test('missing/corrupt entries read as null, never throw', () async {
      SharedPreferences.setMockInitialValues({
        'offline_cache.v1.broken': 'not json',
        'offline_cache.v1.no-date': '{"payload": 1}',
      });
      final cache = OfflineCache();
      expect(await cache.read('absent'), isNull);
      expect(await cache.read('broken'), isNull);
      expect(await cache.read('no-date'), isNull);
    });

    test('staleness: fresh, stale, and future-dated entries', () {
      final now = DateTime(2026, 12, 14, 12, 0);
      CacheEntry at(DateTime t) =>
          CacheEntry(key: 'k', savedAt: t, payload: null);
      expect(
          at(now.subtract(const Duration(hours: 1)))
              .isFresh(const Duration(hours: 24), now: now),
          isTrue);
      expect(
          at(now.subtract(const Duration(days: 2)))
              .isStale(const Duration(hours: 24), now: now),
          isTrue);
      expect(
          at(now.add(const Duration(hours: 1)))
              .isStale(const Duration(hours: 24), now: now),
          isTrue);
    });

    test('oversized payload is refused, remove works', () async {
      final cache = OfflineCache();
      final big = 'x' * (OfflineCache.maxPayloadBytes + 1);
      expect(await cache.save('big', big), isFalse);
      expect(await cache.read('big'), isNull);
      await cache.save('small', {'a': 1});
      await cache.remove('small');
      expect(await cache.read('small'), isNull);
    });

    test('age label Urdu + English', () {
      final now = DateTime(2026, 12, 14, 12, 0);
      expect(formatCacheAge(now, now: now), contains('just now'));
      expect(formatCacheAge(now.subtract(const Duration(minutes: 5)), now: now),
          contains('5 min ago'));
      expect(formatCacheAge(now.subtract(const Duration(hours: 2)), now: now),
          contains('2 hr ago'));
      expect(formatCacheAge(now.subtract(const Duration(days: 3)), now: now),
          contains('3 days ago'));
    });
  });

  group('Backup bundle', () {
    test('manifest counts, skipped tables, total rows', () {
      final exportedAt = DateTime(2026, 12, 14, 6, 30);
      final bundle = buildBackupBundle(
        exportedAt: exportedAt,
        appVersion: '1.1.0',
        tables: const [
          BackupTableResult(table: 'students', rows: [
            {'id': '1', 'full_name': 'علی'},
            {'id': '2', 'full_name': 'Bilal'},
          ]),
          BackupTableResult(table: 'teachers', rows: []),
          BackupTableResult(
            table: 'exam_marks',
            rows: [],
            skippedReason: 'table missing',
          ),
        ],
      );
      final manifest = bundle['manifest'] as Map;
      expect(manifest['appVersion'], '1.1.0');
      expect(manifest['exportedAt'], exportedAt.toIso8601String());
      expect(manifest['totalRows'], 2);
      expect((manifest['tables'] as Map)['students']['rows'], 2);
      expect((manifest['skippedTables'] as Map)['exam_marks'], 'table missing');
      final data = bundle['data'] as Map;
      expect(data.containsKey('exam_marks'), isFalse);
      expect((data['students'] as List).length, 2);
      // JSON encodes cleanly (Urdu included).
      expect(jsonDecode(backupBundleToJson(bundle)), isA<Map>());
    });

    test('filenames are timestamped', () {
      final at = DateTime(2026, 12, 14, 6, 30);
      expect(backupJsonFilename(at), 'faizulkitab_backup_20261214_0630.json');
      expect(backupCsvFilename('fee_vouchers', at),
          'faizulkitab_fee_vouchers_20261214_0630.csv');
    });

    test('per-table CSV: union columns, quoting, nested JSON, empty', () {
      final csv = backupTableToCsv([
        {
          'id': '1',
          'name': 'Ali, A',
          'meta': {'x': 1}
        },
        {'id': '2', 'name': 'Bilal', 'extra': 'only-here'},
      ]);
      final rows = parseCsv(csv);
      expect(rows.first, ['id', 'name', 'meta', 'extra']);
      expect(rows[1][1], 'Ali, A');
      expect(rows[1][2], '{"x":1}');
      expect(rows[2][3], 'only-here');
      expect(backupTableToCsv(const []), isEmpty);
    });

    test('backup table list covers the main tables, excludes profiles', () {
      expect(
          backupTableNames,
          containsAll([
            'students',
            'teachers',
            'classes',
            'sections',
            'subjects',
            'attendance_records',
            'fee_vouchers',
            'fee_payments',
            'financial_transactions',
            'hifz_records',
            'exam_results',
            'exams',
            'notices',
            'timetable_entries',
            'student_diaries',
            'donations',
            'funds',
            'payroll_runs',
            'payslips',
          ]));
      expect(backupTableNames, isNot(contains('profiles')));
    });
  });
}
