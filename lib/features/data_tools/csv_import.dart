import 'dart:convert';

import 'package:faiz_ul_kitab/core/export/csv_export.dart';
import 'package:faiz_ul_kitab/core/utils/phone_utils.dart';

/// CSV import logic for students & teachers (Phase 7, workstream B).
///
/// Everything in this file is pure (no Flutter, no Supabase) so parsing,
/// header mapping and row validation are unit-tested directly. The page
/// (presentation/pages/import_page.dart) only picks the file, shows the
/// preview built here, and hands valid rows to DataToolsService.
///
/// CSV only, by design: the `excel` package conflicts with the `xml`
/// version required by `pdf` (verified Phase 7), so .xlsx files must be
/// saved as CSV from Excel first. The UI says this plainly.

enum ImportKind { students, teachers }

extension ImportKindLabel on ImportKind {
  String get englishLabel =>
      this == ImportKind.students ? 'Students' : 'Teachers';
  String get urduLabel => this == ImportKind.students ? 'طلباء' : 'اساتذہ';
  String get tableName => this == ImportKind.students ? 'students' : 'teachers';

  /// Canonical field that must be unique (roll number / employee ID).
  String get keyField =>
      this == ImportKind.students ? 'roll_number' : 'employee_id';
}

/// Decodes picked file bytes to text. Strips a UTF-8 BOM (Excel writes
/// one); falls back to Latin-1 for legacy files so decoding never throws
/// (Urdu text in such a file would already be lost at save time — the
/// preview makes that visible before anything is imported).
String decodeCsvBytes(List<int> bytes) {
  var start = 0;
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    start = 3;
  }
  final slice = bytes.sublist(start);
  try {
    return utf8.decode(slice);
  } on FormatException {
    return latin1.decode(slice);
  }
}

/// Hand-rolled RFC 4180 CSV parser: quoted fields, embedded commas,
/// doubled quotes (`""`), embedded newlines inside quotes, CRLF or LF
/// line endings, and a leading BOM character are all handled. A final
/// line without a trailing newline is kept. Completely empty trailing
/// lines are dropped.
List<List<String>> parseCsv(String input) {
  var text = input;
  if (text.startsWith('\uFEFF')) text = text.substring(1);

  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var fieldStarted = false; // any char/quote seen for current field

  void endField() {
    row.add(field.toString());
    field.clear();
    fieldStarted = false;
  }

  void endRow() {
    endField();
    rows.add(row);
    row = <String>[];
  }

  var i = 0;
  while (i < text.length) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i += 2;
        } else {
          inQuotes = false;
          i++;
        }
      } else {
        field.write(ch);
        i++;
      }
      continue;
    }
    if (ch == '"' && !fieldStarted) {
      inQuotes = true;
      fieldStarted = true;
      i++;
    } else if (ch == ',') {
      endField();
      i++;
    } else if (ch == '\r') {
      endRow();
      i += (i + 1 < text.length && text[i + 1] == '\n') ? 2 : 1;
    } else if (ch == '\n') {
      endRow();
      i++;
    } else {
      field.write(ch);
      fieldStarted = true;
      i++;
    }
  }
  // Last line without trailing newline (or an unterminated quote — keep
  // what was read; row validation will flag anything unusable).
  if (fieldStarted || row.isNotEmpty) {
    endRow();
  }
  // Drop trailing fully-empty rows produced by blank lines at EOF.
  while (rows.isNotEmpty && rows.last.every((c) => c.trim().isEmpty)) {
    rows.removeLast();
  }
  return rows;
}

/// Normalizes a header cell for alias matching: trims, lower-cases,
/// turns `_`/`-` into spaces and collapses repeated spaces, so
/// `Roll_Number`, `roll-number` and `Roll  Number` all match.
String normalizeHeader(String raw) {
  return raw
      .replaceAll('\uFEFF', '')
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[_\-]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Canonical field → accepted header aliases (English + Urdu). Aliases
/// are stored already normalized; [normalizeHeader] is applied to file
/// headers before lookup.
const Map<String, List<String>> studentHeaderAliases = {
  'roll_number': [
    'roll number',
    'roll no',
    'roll',
    'rollnumber',
    'student id',
    'id',
    'رول نمبر',
    'رول',
  ],
  'full_name': [
    'full name',
    'name',
    'student name',
    'نام',
    'طالب علم کا نام',
    'طالبعلم کا نام',
  ],
  'father_name': [
    'father name',
    'father',
    'guardian name',
    'والد کا نام',
    'والد',
    'سرپرست کا نام',
  ],
  'class_name': [
    'class',
    'grade',
    'class name',
    'grade or department',
    'department',
    'کلاس',
    'درجہ',
    'شعبہ',
    'جماعت',
  ],
  'guardian_phone': [
    'guardian phone',
    'phone',
    'mobile',
    'contact',
    'guardian mobile',
    'phone number',
    'فون نمبر',
    'موبائل نمبر',
    'سرپرست کا نمبر',
    'رابطہ نمبر',
  ],
  'guardian_phone2': [
    'guardian phone 2',
    'phone 2',
    'second phone',
    'alternate phone',
    'دوسرا نمبر',
  ],
  'guardian_relation': ['guardian relation', 'relation', 'رشتہ'],
  'admission_date': [
    'admission date',
    'date of admission',
    'داخلہ تاریخ',
    'تاریخ داخلہ',
  ],
  'date_of_birth': [
    'date of birth',
    'dob',
    'birth date',
    'تاریخ پیدائش',
  ],
  'is_hifz_student': [
    'hifz student',
    'is hifz student',
    'hifz',
    'حفظ',
    'حفظ کا طالب علم',
  ],
  'gender': ['gender', 'sex', 'جنس'],
  'address': ['address', 'پتہ'],
  'previous_school': ['previous school', 'سابقہ مدرسہ', 'سابقہ اسکول'],
  'b_form_number': ['b form number', 'b form', 'ب فارم نمبر', 'ب فارم'],
  'is_active': ['is active', 'active', 'status', 'حالت', 'فعال'],
};

const Map<String, List<String>> teacherHeaderAliases = {
  'employee_id': [
    'employee id',
    'employee no',
    'employee number',
    'staff id',
    'id',
    'ملازم نمبر',
    'ملازم آئی ڈی',
  ],
  'name': ['name', 'full name', 'teacher name', 'نام', 'استاد کا نام'],
  'designation': ['designation', 'title', 'post', 'عہدہ'],
  'department': ['department', 'dept', 'شعبہ'],
  'phone': [
    'phone',
    'mobile',
    'contact',
    'phone number',
    'فون نمبر',
    'موبائل نمبر',
    'رابطہ نمبر',
  ],
  'qualification': ['qualification', 'تعلیم', 'قابلیت'],
  'joining_date': [
    'joining date',
    'date of joining',
    'تاریخ شمولیت',
    'شمولیت کی تاریخ',
  ],
  'status': ['status', 'is active', 'active', 'حالت', 'فعال'],
  'cnic': ['cnic', 'شناختی کارڈ نمبر', 'شناختی کارڈ'],
  'address': ['address', 'پتہ'],
};

Map<String, List<String>> headerAliasesFor(ImportKind kind) =>
    kind == ImportKind.students ? studentHeaderAliases : teacherHeaderAliases;

/// Fields that must have a column in the file AND a value in every row.
List<String> requiredFieldsFor(ImportKind kind) => kind == ImportKind.students
    ? const ['roll_number', 'full_name', 'father_name', 'class_name']
    : const ['employee_id', 'name'];

/// Result of matching file headers to canonical fields.
class HeaderMapping {
  /// canonical field → column index in the file.
  final Map<String, int> columnByField;

  /// Headers that matched nothing (their columns are ignored).
  final List<String> unknownHeaders;

  /// Required fields with no matching column.
  final List<String> missingRequiredFields;

  const HeaderMapping({
    required this.columnByField,
    required this.unknownHeaders,
    required this.missingRequiredFields,
  });

  bool get isUsable => missingRequiredFields.isEmpty;
}

HeaderMapping mapHeaders(List<String> headers, ImportKind kind) {
  final aliases = headerAliasesFor(kind);
  // Reverse index: normalized alias → canonical field. The canonical
  // name itself (e.g. `roll_number` → `roll number`) always matches.
  final byAlias = <String, String>{};
  aliases.forEach((field, names) {
    byAlias[normalizeHeader(field)] = field;
    for (final name in names) {
      byAlias.putIfAbsent(normalizeHeader(name), () => field);
    }
  });

  final columnByField = <String, int>{};
  final unknown = <String>[];
  for (var i = 0; i < headers.length; i++) {
    final raw = headers[i].trim();
    if (raw.isEmpty) continue;
    final field = byAlias[normalizeHeader(raw)];
    if (field == null || columnByField.containsKey(field)) {
      // Unknown header, or a second column for the same field (first
      // one wins; the duplicate is reported as ignored).
      unknown.add(raw);
    } else {
      columnByField[field] = i;
    }
  }
  final missing = requiredFieldsFor(kind)
      .where((f) => !columnByField.containsKey(f))
      .toList();
  return HeaderMapping(
    columnByField: columnByField,
    unknownHeaders: unknown,
    missingRequiredFields: missing,
  );
}

/// One validation problem (or warning) on one row, Urdu + English.
class ImportIssue {
  final String urdu;
  final String english;
  const ImportIssue(this.urdu, this.english);
  String get message => '$urdu / $english';
  @override
  String toString() => message;
}

/// One data row after mapping + validation.
class ImportRow {
  /// Spreadsheet row number (header is row 1, first data row is 2).
  final int rowNumber;

  /// Canonical field → trimmed cell value (only mapped columns).
  final Map<String, String> fields;

  final List<ImportIssue> errors;
  final List<ImportIssue> warnings;

  const ImportRow({
    required this.rowNumber,
    required this.fields,
    required this.errors,
    required this.warnings,
  });

  bool get isValid => errors.isEmpty;
  String valueOf(String field) => fields[field]?.trim() ?? '';
}

/// The full preview the UI shows before importing.
class ImportPreview {
  final ImportKind kind;
  final HeaderMapping mapping;
  final List<ImportRow> rows;

  /// Blank lines skipped inside the file.
  final int skippedEmptyRows;

  /// Class names that do not exist yet and would be created (students
  /// only, when create-missing-classes is on).
  final List<String> newClassNames;

  const ImportPreview({
    required this.kind,
    required this.mapping,
    required this.rows,
    required this.skippedEmptyRows,
    required this.newClassNames,
  });

  List<ImportRow> get validRows => rows.where((r) => r.isValid).toList();
  List<ImportRow> get errorRows => rows.where((r) => !r.isValid).toList();
  int get validCount => validRows.length;
  int get errorCount => errorRows.length;
}

/// Parses an import date: `yyyy-MM-dd`, `dd/MM/yyyy` or `dd-MM-yyyy`.
/// Returns null for anything else (including impossible dates).
DateTime? parseImportDate(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(text);
  final dmy = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$').firstMatch(text);
  int y, m, d;
  if (iso != null) {
    y = int.parse(iso.group(1)!);
    m = int.parse(iso.group(2)!);
    d = int.parse(iso.group(3)!);
  } else if (dmy != null) {
    d = int.parse(dmy.group(1)!);
    m = int.parse(dmy.group(2)!);
    y = int.parse(dmy.group(3)!);
  } else {
    return null;
  }
  final date = DateTime(y, m, d);
  // DateTime rolls overflow values forward (31 Feb → 3 Mar); reject.
  if (date.year != y || date.month != m || date.day != d) return null;
  return date;
}

/// Parses a yes/no cell (English + Urdu). Null = unrecognized.
bool? parseImportBool(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'yes':
    case 'y':
    case 'true':
    case '1':
    case 'active':
    case 'ہاں':
    case 'جی ہاں':
    case 'فعال':
      return true;
    case 'no':
    case 'n':
    case 'false':
    case '0':
    case 'inactive':
    case 'نہیں':
    case 'غیر فعال':
      return false;
    default:
      return null;
  }
}

String _normalizeKey(String value) => value.trim().toLowerCase();

/// Builds the preview for [parsed] CSV rows (first row = headers).
///
/// [existingKeys] are the roll numbers / employee IDs already in the
/// database (any case); rows colliding with them are errors, as are
/// duplicates within the file itself. [knownClassNames] (students) are
/// the existing class names; an unknown class is an error unless
/// [createMissingClasses] is true, in which case it is a warning and
/// the name is collected in [ImportPreview.newClassNames].
ImportPreview buildImportPreview({
  required ImportKind kind,
  required List<List<String>> parsed,
  Set<String> existingKeys = const {},
  Set<String> knownClassNames = const {},
  bool createMissingClasses = true,
}) {
  if (parsed.isEmpty) {
    return ImportPreview(
      kind: kind,
      mapping: HeaderMapping(
        columnByField: const {},
        unknownHeaders: const [],
        missingRequiredFields: requiredFieldsFor(kind),
      ),
      rows: const [],
      skippedEmptyRows: 0,
      newClassNames: const [],
    );
  }

  final mapping = mapHeaders(parsed.first, kind);
  final existing = existingKeys.map(_normalizeKey).toSet();
  final knownClasses = knownClassNames.map(_normalizeKey).toSet();
  final seenInFile = <String, int>{}; // normalized key → first row number
  final newClasses = <String>[];
  final rows = <ImportRow>[];
  var skippedEmpty = 0;

  for (var i = 1; i < parsed.length; i++) {
    final cells = parsed[i];
    if (cells.every((c) => c.trim().isEmpty)) {
      skippedEmpty++;
      continue;
    }
    final fields = <String, String>{};
    mapping.columnByField.forEach((field, column) {
      fields[field] = column < cells.length ? cells[column].trim() : '';
    });
    final errors = <ImportIssue>[];
    final warnings = <ImportIssue>[];
    final rowNumber = i + 1;

    // Required values.
    for (final field in requiredFieldsFor(kind)) {
      if ((fields[field] ?? '').isEmpty &&
          mapping.columnByField.containsKey(field)) {
        errors.add(ImportIssue(
          'ضروری خانہ خالی ہے: $field',
          'Required value missing: $field',
        ));
      }
    }

    // Duplicate key: within file, then against the database.
    final key = _normalizeKey(fields[kind.keyField] ?? '');
    if (key.isNotEmpty) {
      final firstSeen = seenInFile[key];
      if (firstSeen != null) {
        errors.add(ImportIssue(
          'یہ ${kind.keyField} فائل میں دہرایا گیا ہے (پہلی بار قطار $firstSeen)',
          'Duplicate ${kind.keyField} in file (first at row $firstSeen)',
        ));
      } else {
        seenInFile[key] = rowNumber;
        if (existing.contains(key)) {
          errors.add(ImportIssue(
            'یہ ${kind.keyField} پہلے سے ڈیٹا بیس میں موجود ہے',
            'This ${kind.keyField} already exists in the database',
          ));
        }
      }
    }

    void checkPhone(String field) {
      final value = fields[field] ?? '';
      if (value.isNotEmpty && !isValidPakistaniPhone(value)) {
        errors.add(ImportIssue(
          'فون نمبر درست نہیں ہے: $value',
          'Invalid phone number: $value (use 03xx-xxxxxxx)',
        ));
      }
    }

    void checkDate(String field) {
      final value = fields[field] ?? '';
      if (value.isNotEmpty && parseImportDate(value) == null) {
        errors.add(ImportIssue(
          'تاریخ درست نہیں ہے: $value',
          'Invalid date: $value (use yyyy-MM-dd or dd/MM/yyyy)',
        ));
      }
    }

    if (kind == ImportKind.students) {
      checkPhone('guardian_phone');
      checkPhone('guardian_phone2');
      checkDate('admission_date');
      checkDate('date_of_birth');
      final hifz = fields['is_hifz_student'] ?? '';
      if (hifz.isNotEmpty && parseImportBool(hifz) == null) {
        errors.add(ImportIssue(
          'حفظ خانے میں Yes/No لکھیں: $hifz',
          'Hifz column must be Yes/No: $hifz',
        ));
      }
      final active = fields['is_active'] ?? '';
      if (active.isNotEmpty && parseImportBool(active) == null) {
        errors.add(ImportIssue(
          'حالت خانے میں Active/Inactive لکھیں: $active',
          'Status must be Active/Inactive: $active',
        ));
      }
      final gender = fields['gender'] ?? '';
      if (gender.isNotEmpty && normalizeImportGender(gender) == null) {
        errors.add(ImportIssue(
          'جنس درست نہیں ہے: $gender',
          'Gender must be Male/Female: $gender',
        ));
      }
      final className = (fields['class_name'] ?? '').trim();
      if (className.isNotEmpty &&
          !knownClasses.contains(_normalizeKey(className))) {
        if (createMissingClasses) {
          warnings.add(ImportIssue(
            'نئی کلاس بنائی جائے گی: $className',
            'New class will be created: $className',
          ));
          if (!newClasses
              .any((c) => _normalizeKey(c) == _normalizeKey(className))) {
            newClasses.add(className);
          }
        } else {
          errors.add(ImportIssue(
            'یہ کلاس موجود نہیں ہے: $className',
            'Class does not exist: $className',
          ));
        }
      }
    } else {
      checkPhone('phone');
      checkDate('joining_date');
      final status = fields['status'] ?? '';
      if (status.isNotEmpty && parseImportBool(status) == null) {
        errors.add(ImportIssue(
          'حالت خانے میں Active/Inactive لکھیں: $status',
          'Status must be Active/Inactive: $status',
        ));
      }
      final cnic = fields['cnic'] ?? '';
      if (cnic.isNotEmpty &&
          cnic.replaceAll(RegExp(r'[\s-]'), '').length != 13) {
        errors.add(ImportIssue(
          'شناختی کارڈ نمبر 13 ہندسوں کا ہونا چاہیے: $cnic',
          'CNIC must be 13 digits: $cnic',
        ));
      }
    }

    rows.add(ImportRow(
      rowNumber: rowNumber,
      fields: fields,
      errors: errors,
      warnings: warnings,
    ));
  }

  return ImportPreview(
    kind: kind,
    mapping: mapping,
    rows: rows,
    skippedEmptyRows: skippedEmpty,
    newClassNames: newClasses,
  );
}

/// Normalizes a gender cell to `Male`/`Female`, or null if unrecognized.
String? normalizeImportGender(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'male':
    case 'm':
    case 'boy':
    case 'مرد':
    case 'لڑکا':
      return 'Male';
    case 'female':
    case 'f':
    case 'girl':
    case 'عورت':
    case 'لڑکی':
      return 'Female';
    default:
      return null;
  }
}

String _dateOnly(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String? _nullIfEmpty(String value) =>
    value.trim().isEmpty ? null : value.trim();

/// Supabase insert payload for one valid student row. [classId] is the
/// resolved `classes.id` (null when class creation was skipped/failed);
/// `grade_or_department` is always synced to the class name text, the
/// same convention the structure screens use.
Map<String, dynamic> studentImportPayload(ImportRow row, {String? classId}) {
  final className = row.valueOf('class_name');
  final hifzFlag = parseImportBool(row.valueOf('is_hifz_student')) ?? false;
  final isHifz = hifzFlag ||
      className.toLowerCase().contains('hifz') ||
      className.contains('حفظ');
  final admission = parseImportDate(row.valueOf('admission_date'));
  final dob = parseImportDate(row.valueOf('date_of_birth'));
  return {
    'roll_number': row.valueOf('roll_number'),
    'full_name': row.valueOf('full_name'),
    'father_name': row.valueOf('father_name'),
    'grade_or_department': className,
    'is_hifz_student': isHifz,
    'guardian_phone': row.valueOf('guardian_phone'),
    'admission_date': _dateOnly(admission ?? DateTime.now()),
    'is_active': parseImportBool(row.valueOf('is_active')) ?? true,
    'class_id': classId,
    'section_id': null,
    'date_of_birth': dob == null ? null : _dateOnly(dob),
    'gender': normalizeImportGender(row.valueOf('gender')),
    'address': _nullIfEmpty(row.valueOf('address')),
    'guardian_relation': _nullIfEmpty(row.valueOf('guardian_relation')),
    'guardian_phone2': _nullIfEmpty(row.valueOf('guardian_phone2')),
    'previous_school': _nullIfEmpty(row.valueOf('previous_school')),
    'b_form_number': _nullIfEmpty(row.valueOf('b_form_number')),
    'photo_path': null,
  };
}

/// Supabase insert payload for one valid teacher row. Salary/bank
/// columns are deliberately not importable (sensitive; enter them in
/// the app) — such columns in a file are reported as ignored.
Map<String, dynamic> teacherImportPayload(ImportRow row) {
  final joining = parseImportDate(row.valueOf('joining_date'));
  final active = parseImportBool(row.valueOf('status')) ?? true;
  return {
    'employee_id': row.valueOf('employee_id'),
    'name': row.valueOf('name'),
    'designation': row.valueOf('designation'),
    'department': row.valueOf('department'),
    'phone': row.valueOf('phone'),
    'qualification': row.valueOf('qualification'),
    'joining_date': _dateOnly(joining ?? DateTime.now()),
    'status': active ? 'Active' : 'Inactive',
    'cnic': _nullIfEmpty(row.valueOf('cnic')),
    'salary_basic': null,
    'bank_name': null,
    'bank_account': null,
    'address': _nullIfEmpty(row.valueOf('address')),
    'photo_path': null,
  };
}

/// Template CSV for students (headers + one clearly-marked example row
/// the user deletes before importing). Shared via share_plus by the UI.
String studentImportTemplateCsv() {
  return buildCsv(
    const [
      'roll_number',
      'full_name',
      'father_name',
      'class',
      'guardian_phone',
      'admission_date',
      'hifz_student',
      'gender',
      'date_of_birth',
      'address',
    ],
    const [
      [
        'EXAMPLE-1',
        'Example Student (delete this row)',
        'Example Father',
        'Class 1',
        '0300-1234567',
        '2026-04-01',
        'No',
        'Male',
        '2018-01-15',
        'Example address',
      ],
    ],
  );
}

/// Template CSV for teachers.
String teacherImportTemplateCsv() {
  return buildCsv(
    const [
      'employee_id',
      'name',
      'designation',
      'department',
      'phone',
      'qualification',
      'joining_date',
      'status',
      'cnic',
      'address',
    ],
    const [
      [
        'EXAMPLE-T1',
        'Example Teacher (delete this row)',
        'Teacher',
        'Hifz',
        '0300-1234567',
        'Hafiz, FA',
        '2026-04-01',
        'Active',
        '',
        'Example address',
      ],
    ],
  );
}

String importTemplateCsv(ImportKind kind) => kind == ImportKind.students
    ? studentImportTemplateCsv()
    : teacherImportTemplateCsv();
