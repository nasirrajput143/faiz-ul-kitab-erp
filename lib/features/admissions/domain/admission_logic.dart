import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/features/documents/domain/document_logic.dart'
    show phase8SqlFile;

/// Phase 8C admissions pipeline: every inquiry/application is one row
/// of `admission_applications` moving through
/// inquiry → applied → test → interview → accepted / rejected /
/// waitlisted. An accepted application converts into a real student
/// record (prefilled, next free roll in the class) and remembers the
/// new student id, so nobody is admitted twice by accident.
///
/// Before the Phase 8 SQL runs, operations throw
/// [Phase8AdmissionsSetupException] with the Urdu setup message.

const String phase8AdmissionsSetupUrdu =
    'داخلہ درخواستوں کی سہولت ابھی ڈیٹا بیس میں موجود نہیں ہے۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    '$phase8SqlFile فائل چلائیں، پھر دوبارہ کوشش کریں۔';

const String phase8AdmissionsSetupEnglish =
    'Admission applications are not set up in the database yet. '
    'Please ask the administrator to run $phase8SqlFile in the '
    'Supabase SQL Editor, then try again.';

/// Thrown when admissions are used before the Phase 8 SQL has run.
class Phase8AdmissionsSetupException extends UserFacingException {
  const Phase8AdmissionsSetupException({
    super.urduMessage = phase8AdmissionsSetupUrdu,
    super.englishMessage = phase8AdmissionsSetupEnglish,
  });
}

/// Object names created by the Phase 8 admissions SQL. Strict like the
/// Phase 6b/7 checks: the error must mention one of these.
const List<String> phase8AdmissionObjectNames = [
  'admission_applications',
  'applicant_name',
  'desired_class_id',
  'desired_class_text',
  'waitlist_position',
  'converted_student_id',
  'applied_at',
  'decided_at',
];

bool isPhase8AdmissionsSetupMissing(Object? error) {
  if (error == null) return false;
  if (error is Phase8AdmissionsSetupException) return true;
  String? code;
  final text = StringBuffer(error.toString());
  if (error is PostgrestException) {
    code = error.code;
    text
      ..write(' ${error.message}')
      ..write(' ${error.details ?? ''}')
      ..write(' ${error.hint ?? ''}');
  }
  final lower = text.toString().toLowerCase();
  if (!phase8AdmissionObjectNames.any(lower.contains)) return false;
  if (code == '42P01' ||
      code == '42703' ||
      code == 'PGRST205' ||
      code == 'PGRST204') {
    return true;
  }
  return lower.contains('42p01') ||
      lower.contains('42703') ||
      lower.contains('pgrst205') ||
      lower.contains('pgrst204') ||
      lower.contains('does not exist') ||
      lower.contains('schema cache') ||
      lower.contains('could not find') ||
      (lower.contains('column') && lower.contains('not found')) ||
      (lower.contains('relation') && lower.contains('not found'));
}

// ---------------------------------------------------------------------------
// Statuses
// ---------------------------------------------------------------------------

/// Pipeline stages in display order.
const List<String> admissionStatuses = [
  'inquiry',
  'applied',
  'test',
  'interview',
  'waitlisted',
  'accepted',
  'rejected',
];

String normalizeAdmissionStatus(String? status) {
  final value = (status ?? '').trim().toLowerCase();
  return admissionStatuses.contains(value) ? value : 'inquiry';
}

/// Bilingual stage label.
String admissionStatusLabel(String status) {
  switch (normalizeAdmissionStatus(status)) {
    case 'applied':
      return 'Applied / درخواست موصول';
    case 'test':
      return 'Test / امتحان';
    case 'interview':
      return 'Interview / انٹرویو';
    case 'waitlisted':
      return 'Waitlisted / انتظار فہرست';
    case 'accepted':
      return 'Accepted / منظور';
    case 'rejected':
      return 'Rejected / مسترد';
    default:
      return 'Inquiry / استفسار';
  }
}

/// Sensible next stages from [status]. The pipeline is guided, not a
/// straitjacket: a rejected applicant can be reopened, an accepted
/// one can still be waitlisted before conversion.
List<String> allowedNextStatuses(String status) {
  switch (normalizeAdmissionStatus(status)) {
    case 'inquiry':
      return const ['applied', 'test', 'interview', 'waitlisted', 'rejected'];
    case 'applied':
      return const ['test', 'interview', 'accepted', 'waitlisted', 'rejected'];
    case 'test':
      return const ['interview', 'accepted', 'waitlisted', 'rejected'];
    case 'interview':
      return const ['accepted', 'waitlisted', 'rejected'];
    case 'waitlisted':
      return const ['accepted', 'applied', 'rejected'];
    case 'accepted':
      return const ['waitlisted', 'rejected'];
    case 'rejected':
      return const ['inquiry', 'applied'];
    default:
      return const [];
  }
}

bool isDecidedStatus(String status) =>
    status == 'accepted' || status == 'rejected';

// ---------------------------------------------------------------------------
// Record
// ---------------------------------------------------------------------------

/// One row of `admission_applications`.
class AdmissionApplication {
  final String id;
  final String applicantName;
  final String fatherName;
  final String guardianPhone;
  final String? desiredClassId;
  final String desiredClassText;
  final DateTime? dateOfBirth;
  final String previousSchool;
  final String status;
  final int? waitlistPosition;
  final String notes;
  final DateTime? appliedAt;
  final DateTime? decidedAt;
  final String? convertedStudentId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AdmissionApplication({
    required this.id,
    required this.applicantName,
    this.fatherName = '',
    this.guardianPhone = '',
    this.desiredClassId,
    this.desiredClassText = '',
    this.dateOfBirth,
    this.previousSchool = '',
    this.status = 'inquiry',
    this.waitlistPosition,
    this.notes = '',
    this.appliedAt,
    this.decidedAt,
    this.convertedStudentId,
    this.createdAt,
    this.updatedAt,
  });

  factory AdmissionApplication.fromJson(Map<String, dynamic> json) {
    String text(String key) => json[key]?.toString().trim() ?? '';
    String? nullableText(String key) {
      final value = text(key);
      return value.isEmpty ? null : value;
    }

    DateTime? date(String key) =>
        json[key] == null ? null : DateTime.tryParse(json[key].toString());

    return AdmissionApplication(
      id: text('id'),
      applicantName: text('applicant_name'),
      fatherName: text('father_name'),
      guardianPhone: text('guardian_phone'),
      desiredClassId: nullableText('desired_class_id'),
      desiredClassText: text('desired_class_text'),
      dateOfBirth: date('date_of_birth'),
      previousSchool: text('previous_school'),
      status: normalizeAdmissionStatus(text('status')),
      waitlistPosition: (json['waitlist_position'] as num?)?.toInt(),
      notes: text('notes'),
      appliedAt: date('applied_at'),
      decidedAt: date('decided_at'),
      convertedStudentId: nullableText('converted_student_id'),
      createdAt: date('created_at'),
      updatedAt: date('updated_at'),
    );
  }

  bool get isConverted =>
      convertedStudentId != null && convertedStudentId!.trim().isNotEmpty;

  /// Only an accepted, not-yet-converted application becomes a student.
  bool get canConvert => status == 'accepted' && !isConverted;

  /// Class label for display: the free text captured at inquiry time
  /// (kept synced to the picked class name by the form).
  String get classLabel => desiredClassText.trim();
}

// ---------------------------------------------------------------------------
// Status moves / waitlist ordering (pure, unit-tested)
// ---------------------------------------------------------------------------

/// Column updates for moving [application] to [newStatus] at [now].
/// [nextWaitlistPosition] is required when moving TO waitlisted (the
/// caller computes max+1); moving away clears the position.
/// decided_at is stamped on accepted/rejected and cleared otherwise;
/// applied_at is stamped the first time the application reaches
/// 'applied' or beyond and then kept.
Map<String, dynamic> statusUpdateFields(
  AdmissionApplication application,
  String newStatus, {
  required DateTime now,
  int? nextWaitlistPosition,
}) {
  final status = normalizeAdmissionStatus(newStatus);
  final fields = <String, dynamic>{
    'status': status,
    'waitlist_position':
        status == 'waitlisted' ? (nextWaitlistPosition ?? 1) : null,
    'decided_at': isDecidedStatus(status) ? now.toIso8601String() : null,
    'updated_at': now.toIso8601String(),
  };
  const appliedOrBeyond = {
    'applied',
    'test',
    'interview',
    'waitlisted',
    'accepted',
  };
  if (appliedOrBeyond.contains(status) && application.appliedAt == null) {
    fields['applied_at'] = now.toIso8601String();
  }
  return fields;
}

/// Waitlisted applications in queue order: explicit position first
/// (nulls last), then oldest application, then name — deterministic
/// even if positions have gaps or duplicates from manual edits.
List<AdmissionApplication> sortedWaitlist(
    List<AdmissionApplication> applications) {
  final waitlisted =
      applications.where((a) => a.status == 'waitlisted').toList();
  waitlisted.sort((a, b) {
    final pa = a.waitlistPosition ?? 1 << 30;
    final pb = b.waitlistPosition ?? 1 << 30;
    if (pa != pb) return pa.compareTo(pb);
    final da = a.appliedAt ?? a.createdAt;
    final db = b.appliedAt ?? b.createdAt;
    if (da != null && db != null && da != db) return da.compareTo(db);
    if (da == null && db != null) return 1;
    if (da != null && db == null) return -1;
    return a.applicantName.toLowerCase().compareTo(
          b.applicantName.toLowerCase(),
        );
  });
  return waitlisted;
}

/// Position (1-based) each waitlisted id should carry after
/// renumbering the queue in [sortedWaitlist] order — heals gaps.
Map<String, int> renumberedWaitlistPositions(
    List<AdmissionApplication> applications) {
  final ordered = sortedWaitlist(applications);
  return {
    for (var i = 0; i < ordered.length; i++) ordered[i].id: i + 1,
  };
}

/// Ids of the waitlist after moving [applicationId] one step
/// [direction] (-1 up / +1 down); unchanged at the ends or when the
/// id is not waitlisted.
List<String> movedWaitlistOrder(
  List<AdmissionApplication> applications,
  String applicationId,
  int direction,
) {
  final ids = sortedWaitlist(applications).map((a) => a.id).toList();
  final index = ids.indexOf(applicationId);
  if (index < 0 || direction == 0) return ids;
  final target = index + (direction < 0 ? -1 : 1);
  if (target < 0 || target >= ids.length) return ids;
  final moved = ids.removeAt(index);
  ids.insert(target, moved);
  return ids;
}

/// Groups applications by status in pipeline order; waitlisted group
/// is queue-ordered, other groups newest first. Empty groups omitted
/// unless [includeEmpty].
Map<String, List<AdmissionApplication>> groupByStatus(
  List<AdmissionApplication> applications, {
  bool includeEmpty = false,
}) {
  final groups = <String, List<AdmissionApplication>>{};
  for (final status in admissionStatuses) {
    final inStatus = applications.where((a) => a.status == status).toList();
    if (status == 'waitlisted') {
      groups[status] = sortedWaitlist(inStatus);
    } else {
      inStatus.sort((a, b) {
        final da = a.createdAt ?? a.appliedAt;
        final db = b.createdAt ?? b.appliedAt;
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return db.compareTo(da);
      });
      groups[status] = inStatus;
    }
    if (!includeEmpty && groups[status]!.isEmpty) groups.remove(status);
  }
  return groups;
}

// ---------------------------------------------------------------------------
// Convert to student (pure parts)
// ---------------------------------------------------------------------------

/// Splits a roll number into its prefix and trailing number, e.g.
/// "FK-12" → ("FK-", 12), "12" → ("", 12), "A" → ("A", null).
(String, int?) splitRollNumber(String roll) {
  final trimmed = roll.trim();
  final match = RegExp(r'^(.*?)(\d+)$').firstMatch(trimmed);
  if (match == null) return (trimmed, null);
  return (match.group(1) ?? '', int.tryParse(match.group(2) ?? ''));
}

/// Next free roll number for a class.
///
/// Roll numbers are unique across the whole madrasa (Phase 5 index),
/// so the candidate must avoid [allRolls] globally, while its shape
/// follows the class: the dominant prefix among [classRolls] and one
/// past the highest number with that prefix. With no numeric rolls in
/// the class it starts at 1 and walks up past any global collision.
String nextFreeRoll({
  required Iterable<String> classRolls,
  required Iterable<String> allRolls,
}) {
  final taken = allRolls.map((r) => r.trim().toLowerCase()).toSet();
  final prefixCounts = <String, int>{};
  final prefixMax = <String, int>{};
  for (final roll in classRolls) {
    final (prefix, number) = splitRollNumber(roll);
    if (number == null) continue;
    prefixCounts[prefix] = (prefixCounts[prefix] ?? 0) + 1;
    if (number > (prefixMax[prefix] ?? 0)) prefixMax[prefix] = number;
  }
  var prefix = '';
  var bestCount = -1;
  prefixCounts.forEach((candidate, count) {
    if (count > bestCount) {
      bestCount = count;
      prefix = candidate;
    }
  });
  var next = (prefixMax[prefix] ?? 0) + 1;
  while (taken.contains('$prefix$next'.toLowerCase())) {
    next++;
  }
  return '$prefix$next';
}

bool _looksLikeHifz(String text) {
  final lower = text.trim().toLowerCase();
  return lower.contains('hifz') || text.contains('حفظ');
}

String _dateOnly(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// The students-table insert payload for converting [application],
/// prefilled from the application. [className] is the resolved name
/// of the chosen class (kept in grade_or_department, the legacy
/// display column); [rollNumber] comes from [nextFreeRoll] or the
/// admin's edit in the convert dialog. Phase 6a columns are included;
/// the datasource strips them and retries before that SQL has run,
/// exactly like StudentRemoteDataSourceImpl.
Map<String, dynamic> studentPayloadFromApplication(
  AdmissionApplication application, {
  required String rollNumber,
  required String? classId,
  required String className,
  required DateTime admissionDate,
}) {
  final grade = className.trim().isNotEmpty
      ? className.trim()
      : application.desiredClassText.trim();
  return {
    'roll_number': rollNumber.trim(),
    'full_name': application.applicantName.trim(),
    'father_name': application.fatherName.trim(),
    'grade_or_department': grade,
    'is_hifz_student': _looksLikeHifz(grade),
    'guardian_phone': application.guardianPhone.trim(),
    'admission_date': admissionDate.toIso8601String(),
    'is_active': true,
    // Phase 6a columns.
    'class_id':
        (classId == null || classId.trim().isEmpty) ? null : classId.trim(),
    'section_id': null,
    'date_of_birth': application.dateOfBirth == null
        ? null
        : _dateOnly(application.dateOfBirth!),
    'gender': null,
    'address': null,
    'guardian_relation': null,
    'guardian_phone2': null,
    'previous_school': application.previousSchool.trim().isEmpty
        ? null
        : application.previousSchool.trim(),
    'b_form_number': null,
    'photo_path': null,
  };
}
