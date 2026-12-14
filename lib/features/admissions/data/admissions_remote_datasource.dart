import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/admissions/domain/admission_logic.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart'
    show studentPhase6Columns;

/// A class the applicant can be aimed at (id + display name).
class AdmissionClassOption {
  final String id;
  final String name;

  const AdmissionClassOption({required this.id, required this.name});
}

/// Result of converting an accepted application into a student.
class ConvertedStudent {
  final String studentId;
  final String rollNumber;

  const ConvertedStudent({required this.studentId, required this.rollNumber});
}

/// Phase 8C admissions backed by `admission_applications`. Missing
/// table (Phase 8 SQL not run) throws [Phase8AdmissionsSetupException]
/// so the page shows the Urdu setup message. RLS (admin/principal) is
/// enforced in SQL; the router + page gate the UI the same way.
class AdmissionsRemoteDataSource {
  final SupabaseClientService? supabaseService;

  AdmissionsRemoteDataSource({this.supabaseService});

  static const String table = 'admission_applications';

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      if (isPhase8AdmissionsSetupMissing(e)) {
        throw const Phase8AdmissionsSetupException();
      }
      rethrow;
    }
  }

  Future<List<AdmissionApplication>> listApplications() {
    return _guard(() async {
      final data = await _client
          .from(table)
          .select()
          .order('created_at', ascending: false);
      return (data as List)
          .map((item) => AdmissionApplication.fromJson(
              Map<String, dynamic>.from(item as Map)))
          .toList();
    });
  }

  /// Creates an application. applied_at is stamped immediately when
  /// the starting status is 'applied' or beyond.
  Future<AdmissionApplication> createApplication({
    required String applicantName,
    String fatherName = '',
    String guardianPhone = '',
    String? desiredClassId,
    String desiredClassText = '',
    DateTime? dateOfBirth,
    String previousSchool = '',
    String status = 'inquiry',
    String notes = '',
  }) {
    return _guard(() async {
      final now = DateTime.now();
      final normalizedStatus = normalizeAdmissionStatus(status);
      var waitlistPosition = null as int?;
      if (normalizedStatus == 'waitlisted') {
        waitlistPosition = await _nextWaitlistPosition();
      }
      final row = await _client
          .from(table)
          .insert({
            'applicant_name': applicantName.trim(),
            'father_name': fatherName.trim(),
            'guardian_phone': guardianPhone.trim(),
            'desired_class_id':
                (desiredClassId == null || desiredClassId.trim().isEmpty)
                    ? null
                    : desiredClassId.trim(),
            'desired_class_text': desiredClassText.trim(),
            'date_of_birth': dateOfBirth == null
                ? null
                : '${dateOfBirth.year.toString().padLeft(4, '0')}-'
                    '${dateOfBirth.month.toString().padLeft(2, '0')}-'
                    '${dateOfBirth.day.toString().padLeft(2, '0')}',
            'previous_school': previousSchool.trim(),
            'status': normalizedStatus,
            'waitlist_position': waitlistPosition,
            'notes': notes.trim(),
            'applied_at':
                normalizedStatus == 'inquiry' || normalizedStatus == 'rejected'
                    ? null
                    : now.toIso8601String(),
            'decided_at': isDecidedStatus(normalizedStatus)
                ? now.toIso8601String()
                : null,
          })
          .select()
          .single();
      return AdmissionApplication.fromJson(Map<String, dynamic>.from(row));
    });
  }

  /// Edits the descriptive fields (not status — see [updateStatus]).
  Future<void> updateApplicationDetails(
    AdmissionApplication application, {
    required String applicantName,
    required String fatherName,
    required String guardianPhone,
    required String? desiredClassId,
    required String desiredClassText,
    required DateTime? dateOfBirth,
    required String previousSchool,
    required String notes,
  }) {
    return _guard(() async {
      final updated = await _client
          .from(table)
          .update({
            'applicant_name': applicantName.trim(),
            'father_name': fatherName.trim(),
            'guardian_phone': guardianPhone.trim(),
            'desired_class_id':
                (desiredClassId == null || desiredClassId.trim().isEmpty)
                    ? null
                    : desiredClassId.trim(),
            'desired_class_text': desiredClassText.trim(),
            'date_of_birth': dateOfBirth == null
                ? null
                : '${dateOfBirth.year.toString().padLeft(4, '0')}-'
                    '${dateOfBirth.month.toString().padLeft(2, '0')}-'
                    '${dateOfBirth.day.toString().padLeft(2, '0')}',
            'previous_school': previousSchool.trim(),
            'notes': notes.trim(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', application.id)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
          'The application could not be saved. You may not have '
          'permission to edit it.',
        );
      }
    });
  }

  Future<int> _nextWaitlistPosition() async {
    final rows = await _client
        .from(table)
        .select('waitlist_position')
        .eq('status', 'waitlisted');
    var max = 0;
    for (final row in rows as List) {
      final position =
          (Map<String, dynamic>.from(row as Map)['waitlist_position'] as num?)
              ?.toInt();
      if (position != null && position > max) max = position;
    }
    return max + 1;
  }

  /// Moves [application] to [newStatus] (waitlist position, decided /
  /// applied stamps handled by [statusUpdateFields]). Leaving the
  /// waitlist renumbers the remaining queue so positions stay 1..n.
  Future<void> updateStatus(
    AdmissionApplication application,
    String newStatus,
  ) async {
    if (application.isConverted) {
      throw const UserFacingException(
        urduMessage: 'یہ درخواست طالب علم میں تبدیل ہو چکی ہے، '
            'اس کی حالت اب نہیں بدلی جا سکتی۔',
        englishMessage:
            'This application has already been converted to a student; '
            'its status can no longer change.',
      );
    }
    final status = normalizeAdmissionStatus(newStatus);
    await _guard(() async {
      final fields = statusUpdateFields(
        application,
        status,
        now: DateTime.now(),
        nextWaitlistPosition:
            status == 'waitlisted' ? await _nextWaitlistPosition() : null,
      );
      final updated = await _client
          .from(table)
          .update(fields)
          .eq('id', application.id)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
          'The status could not be changed. You may not have '
          'permission to edit this application.',
        );
      }
    });
    if (application.status == 'waitlisted' && status != 'waitlisted') {
      await _renumberWaitlist();
    }
  }

  /// Persists a new waitlist order (ids front-to-back, positions 1..n).
  Future<void> reorderWaitlist(List<String> orderedIds) async {
    await _guard(() async {
      for (var i = 0; i < orderedIds.length; i++) {
        await _client
            .from(table)
            .update({
              'waitlist_position': i + 1,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', orderedIds[i])
            .eq('status', 'waitlisted');
      }
    });
  }

  Future<void> _renumberWaitlist() async {
    try {
      final applications = await listApplications();
      final positions = renumberedWaitlistPositions(applications);
      final orderedIds = positions.keys.toList()
        ..sort((a, b) => positions[a]!.compareTo(positions[b]!));
      await reorderWaitlist(orderedIds);
    } catch (_) {
      // Cosmetic only: queue order also falls back to applied date.
    }
  }

  /// Classes for the desired-class picker. Empty before the Phase 6a
  /// SQL runs — the form then relies on the free-text class name.
  Future<List<AdmissionClassOption>> fetchClasses() async {
    try {
      final data = await _client
          .from('classes')
          .select('id, name, level_order')
          .order('level_order')
          .order('name');
      return (data as List)
          .map((item) {
            final map = Map<String, dynamic>.from(item as Map);
            return AdmissionClassOption(
              id: map['id']?.toString() ?? '',
              name: map['name']?.toString() ?? '',
            );
          })
          .where((c) => c.id.isNotEmpty && c.name.isNotEmpty)
          .toList();
    } catch (e) {
      if (isPhase6SetupMissing(e)) return const [];
      rethrow;
    }
  }

  /// Roll numbers currently in use: every student's (global uniqueness)
  /// and the subset belonging to [classId] / [className].
  Future<({List<String> allRolls, List<String> classRolls})> fetchRolls({
    String? classId,
    String className = '',
  }) async {
    Future<List<dynamic>> query(String columns) async {
      final data = await _client.from('students').select(columns);
      return data as List<dynamic>;
    }

    List<dynamic> rows;
    try {
      rows = await query('roll_number, class_id, grade_or_department');
    } catch (e) {
      if (!isPhase6SetupMissing(e)) rethrow;
      rows = await query('roll_number, grade_or_department');
    }
    final allRolls = <String>[];
    final classRolls = <String>[];
    for (final row in rows) {
      final map = Map<String, dynamic>.from(row as Map);
      final roll = map['roll_number']?.toString().trim() ?? '';
      if (roll.isEmpty) continue;
      allRolls.add(roll);
      final inClass = (classId != null &&
              classId.trim().isNotEmpty &&
              map['class_id']?.toString() == classId.trim()) ||
          (className.trim().isNotEmpty &&
              (map['grade_or_department']?.toString().trim().toLowerCase() ??
                      '') ==
                  className.trim().toLowerCase());
      if (inClass) classRolls.add(roll);
    }
    return (allRolls: allRolls, classRolls: classRolls);
  }

  /// Converts an accepted application into a student record and links
  /// it back (converted_student_id). When [autoRoll] is true a roll
  /// collision (another admission saved first) recomputes the next
  /// free roll and retries; a hand-typed roll surfaces the duplicate
  /// error instead of silently changing.
  Future<ConvertedStudent> convertToStudent(
    AdmissionApplication application, {
    required String rollNumber,
    required String? classId,
    required String className,
    bool autoRoll = true,
  }) async {
    if (application.isConverted) {
      throw const UserFacingException(
        urduMessage: 'یہ درخواست پہلے ہی طالب علم میں تبدیل ہو چکی ہے۔',
        englishMessage:
            'This application has already been converted to a student.',
      );
    }
    if (application.status != 'accepted') {
      throw const UserFacingException(
        urduMessage: 'صرف منظور شدہ درخواست کو طالب علم بنایا جا سکتا ہے۔',
        englishMessage:
            'Only an accepted application can be converted to a student.',
      );
    }

    var roll = rollNumber.trim();
    Map<String, dynamic>? studentRow;
    for (var attempt = 0; attempt < 3 && studentRow == null; attempt++) {
      final payload = studentPayloadFromApplication(
        application,
        rollNumber: roll,
        classId: classId,
        className: className,
        admissionDate: DateTime.now(),
      );
      try {
        studentRow = await _insertStudent(payload);
      } catch (e) {
        final isRollClash = e is PostgrestException &&
            (e.code == '23505' ||
                '${e.message} ${e.details ?? ''}'
                    .toLowerCase()
                    .contains('roll_number'));
        if (!isRollClash || !autoRoll || attempt == 2) rethrow;
        final rolls = await fetchRolls(classId: classId, className: className);
        roll = nextFreeRoll(
          classRolls: rolls.classRolls,
          allRolls: rolls.allRolls,
        );
      }
    }
    final studentId = studentRow!['id']?.toString() ?? '';
    final savedRoll = studentRow['roll_number']?.toString() ?? roll;

    try {
      await _guard(() async {
        final updated = await _client
            .from(table)
            .update({
              'converted_student_id': studentId,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', application.id)
            .select('id');
        if ((updated as List).isEmpty) {
          throw StateError('Application link update affected no rows.');
        }
      });
    } catch (e) {
      // The student exists; say so plainly so staff do not convert
      // again and create a duplicate.
      throw UserFacingException(
        urduMessage: 'طالب علم بن گیا ہے (رول نمبر $savedRoll)، مگر '
            'درخواست سے اس کا ربط محفوظ نہیں ہو سکا۔ دوبارہ تبدیل نہ کریں؛ '
            'منتظم کو بتائیں۔',
        englishMessage:
            'The student was created (roll $savedRoll) but linking it '
            'back to the application failed. Do not convert again; '
            'please tell the administrator.',
      );
    }
    return ConvertedStudent(studentId: studentId, rollNumber: savedRoll);
  }

  /// Inserts a student, retrying once without the Phase 6a columns
  /// when that SQL has not run yet (same pattern as the student
  /// datasource).
  Future<Map<String, dynamic>> _insertStudent(
      Map<String, dynamic> payload) async {
    try {
      final row =
          await _client.from('students').insert(payload).select().single();
      return Map<String, dynamic>.from(row);
    } catch (e) {
      if (!isPhase6SetupMissing(e)) rethrow;
      final stripped = Map<String, dynamic>.from(payload)
        ..removeWhere((key, _) => studentPhase6Columns.contains(key));
      final row =
          await _client.from('students').insert(stripped).select().single();
      return Map<String, dynamic>.from(row);
    }
  }
}
