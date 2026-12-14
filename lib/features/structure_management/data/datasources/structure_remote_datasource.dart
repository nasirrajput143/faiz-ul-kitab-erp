import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/structure_management/data/models/structure_models.dart';
import 'package:faiz_ul_kitab/features/structure_management/domain/entities/structure.dart';

/// Phase 6a structure data: academic years, classes, sections,
/// subjects, subject assignments, and bulk promotion.
///
/// Graceful degradation: when supabase/phase6a_structure.sql has not
/// run yet, every method throws [Phase6SetupException] (Urdu setup
/// message naming the file) instead of a raw PostgREST error, so
/// callers can show the setup state or fall back to the old free-text
/// grade field. Other errors (RLS denial, duplicate name) propagate
/// and are mapped by friendlyError as usual.
abstract class StructureRemoteDataSource {
  Future<StructureSnapshot> loadStructure();

  Future<AcademicYear> addAcademicYear({
    required String name,
    DateTime? startDate,
    DateTime? endDate,
  });
  Future<void> updateAcademicYear(AcademicYear year);
  Future<void> setCurrentAcademicYear(String yearId);
  Future<void> deleteAcademicYear(String yearId);

  Future<SchoolClass> addClass({
    required String name,
    required int levelOrder,
    String? academicYearId,
  });
  Future<void> updateClass(SchoolClass schoolClass);
  Future<void> deleteClass(String classId);

  Future<ClassSection> addSection({
    required String classId,
    required String name,
    String? classTeacherId,
    int? capacity,
  });
  Future<void> updateSection(ClassSection section);
  Future<void> deleteSection(String sectionId);

  Future<Subject> addSubject({required String name, String? code});
  Future<void> updateSubject(Subject subject);
  Future<void> deleteSubject(String subjectId);

  Future<SubjectAssignment> addAssignment({
    required String classId,
    String? sectionId,
    required String subjectId,
    required String teacherId,
  });
  Future<void> deleteAssignment(String assignmentId);

  /// Students currently in a class (optionally one section), as
  /// promotion candidates, ordered by roll number.
  Future<List<PromotionCandidate>> getPromotionCandidates({
    required String classId,
    String? sectionId,
  });

  /// Moves [candidates] into the target class/section, keeping each
  /// roll number when free in the target and assigning the next free
  /// roll otherwise (see [assignPromotionRolls]). grade_or_department
  /// is synced to the target class name. Per-student failures are
  /// collected in the result instead of aborting the whole batch.
  Future<PromotionResult> promoteStudents({
    required List<PromotionCandidate> candidates,
    required SchoolClass targetClass,
    String? targetSectionId,
  });

  /// studentId -> (classId, sectionId) for every linked student.
  /// Used by the attendance roster class/section filter.
  Future<Map<String, ({String? classId, String? sectionId})>>
      getStudentClassLinks();
}

class StructureRemoteDataSourceImpl implements StructureRemoteDataSource {
  final SupabaseClientService? supabaseService;

  StructureRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  /// Runs [operation], translating "phase6a SQL not run yet" into a
  /// [Phase6SetupException]. Everything else propagates unchanged.
  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } catch (e) {
      if (isPhase6SetupMissing(e)) {
        throw const Phase6SetupException();
      }
      rethrow;
    }
  }

  List<Map<String, dynamic>> _rows(dynamic data) {
    return (data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  @override
  Future<StructureSnapshot> loadStructure() {
    return _guard(() async {
      final client = _client;
      final years = await client
          .from('academic_years')
          .select()
          .order('created_at', ascending: true);
      final classes = await client
          .from('classes')
          .select()
          .order('level_order', ascending: true)
          .order('name', ascending: true);
      final sections =
          await client.from('sections').select().order('name', ascending: true);
      final subjects =
          await client.from('subjects').select().order('name', ascending: true);
      final assignments = await client.from('subject_assignments').select();
      return StructureSnapshot(
        academicYears: _rows(years).map(academicYearFromJson).toList(),
        classes: _rows(classes).map(schoolClassFromJson).toList(),
        sections: _rows(sections).map(classSectionFromJson).toList(),
        subjects: _rows(subjects).map(subjectFromJson).toList(),
        assignments: _rows(assignments).map(subjectAssignmentFromJson).toList(),
      );
    });
  }

  // -- Academic years -------------------------------------------------------

  @override
  Future<AcademicYear> addAcademicYear({
    required String name,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    return _guard(() async {
      final row = await _client
          .from('academic_years')
          .insert(academicYearPayload(
            name: name,
            startDate: startDate,
            endDate: endDate,
          ))
          .select()
          .single();
      return academicYearFromJson(Map<String, dynamic>.from(row));
    });
  }

  @override
  Future<void> updateAcademicYear(AcademicYear year) {
    return _guard(() async {
      final updated = await _client
          .from('academic_years')
          .update(academicYearPayload(
            name: year.name,
            startDate: year.startDate,
            endDate: year.endDate,
          ))
          .eq('id', year.id)
          .select('id');
      _ensureUpdated(updated, 'academic year');
    });
  }

  @override
  Future<void> setCurrentAcademicYear(String yearId) {
    return _guard(() async {
      final client = _client;
      // Clear the old current year first: the partial unique index
      // allows at most one is_current row at any moment.
      await client
          .from('academic_years')
          .update({'is_current': false}).eq('is_current', true);
      final updated = await client
          .from('academic_years')
          .update({'is_current': true})
          .eq('id', yearId)
          .select('id, name');
      _ensureUpdated(updated, 'academic year');
      // Keep the printed academic year (receipts/reports read
      // institution_settings.academic_year) in step. Best-effort: a
      // missing settings row simply updates nothing.
      final rows = _rows(updated);
      final yearName = rows.isEmpty ? '' : rows.first['name']?.toString() ?? '';
      if (yearName.trim().isNotEmpty) {
        try {
          await client
              .from('institution_settings')
              .update({'academic_year': yearName.trim()}).not('id', 'is', null);
        } catch (_) {
          // Settings sync must not undo a successful year switch; the
          // year can still be typed in Settings by hand.
        }
      }
    });
  }

  @override
  Future<void> deleteAcademicYear(String yearId) {
    return _guard(() async {
      final deleted = await _client
          .from('academic_years')
          .delete()
          .eq('id', yearId)
          .select('id');
      _ensureUpdated(deleted, 'academic year');
    });
  }

  // -- Classes --------------------------------------------------------------

  @override
  Future<SchoolClass> addClass({
    required String name,
    required int levelOrder,
    String? academicYearId,
  }) {
    return _guard(() async {
      final row = await _client
          .from('classes')
          .insert(schoolClassPayload(
            name: name,
            levelOrder: levelOrder,
            academicYearId: academicYearId,
          ))
          .select()
          .single();
      return schoolClassFromJson(Map<String, dynamic>.from(row));
    });
  }

  @override
  Future<void> updateClass(SchoolClass schoolClass) {
    return _guard(() async {
      final updated = await _client
          .from('classes')
          .update(schoolClassPayload(
            name: schoolClass.name,
            levelOrder: schoolClass.levelOrder,
            academicYearId: schoolClass.academicYearId,
          ))
          .eq('id', schoolClass.id)
          .select('id');
      _ensureUpdated(updated, 'class');
      // Keep the legacy text column synced for students in this class
      // so older screens/reports show the new name immediately.
      await _client
          .from('students')
          .update({'grade_or_department': schoolClass.name.trim()}).eq(
              'class_id', schoolClass.id);
    });
  }

  @override
  Future<void> deleteClass(String classId) {
    return _guard(() async {
      // Sections/assignments cascade; students.class_id is set null
      // by the FK, their grade text stays as the record.
      final deleted =
          await _client.from('classes').delete().eq('id', classId).select('id');
      _ensureUpdated(deleted, 'class');
    });
  }

  // -- Sections -------------------------------------------------------------

  @override
  Future<ClassSection> addSection({
    required String classId,
    required String name,
    String? classTeacherId,
    int? capacity,
  }) {
    return _guard(() async {
      final row = await _client
          .from('sections')
          .insert(classSectionPayload(
            classId: classId,
            name: name,
            classTeacherId: classTeacherId,
            capacity: capacity,
          ))
          .select()
          .single();
      return classSectionFromJson(Map<String, dynamic>.from(row));
    });
  }

  @override
  Future<void> updateSection(ClassSection section) {
    return _guard(() async {
      final updated = await _client
          .from('sections')
          .update(classSectionPayload(
            classId: section.classId,
            name: section.name,
            classTeacherId: section.classTeacherId,
            capacity: section.capacity,
          ))
          .eq('id', section.id)
          .select('id');
      _ensureUpdated(updated, 'section');
    });
  }

  @override
  Future<void> deleteSection(String sectionId) {
    return _guard(() async {
      final deleted = await _client
          .from('sections')
          .delete()
          .eq('id', sectionId)
          .select('id');
      _ensureUpdated(deleted, 'section');
    });
  }

  // -- Subjects -------------------------------------------------------------

  @override
  Future<Subject> addSubject({required String name, String? code}) {
    return _guard(() async {
      final row = await _client
          .from('subjects')
          .insert(subjectPayload(name: name, code: code))
          .select()
          .single();
      return subjectFromJson(Map<String, dynamic>.from(row));
    });
  }

  @override
  Future<void> updateSubject(Subject subject) {
    return _guard(() async {
      final updated = await _client
          .from('subjects')
          .update(subjectPayload(name: subject.name, code: subject.code))
          .eq('id', subject.id)
          .select('id');
      _ensureUpdated(updated, 'subject');
    });
  }

  @override
  Future<void> deleteSubject(String subjectId) {
    return _guard(() async {
      final deleted = await _client
          .from('subjects')
          .delete()
          .eq('id', subjectId)
          .select('id');
      _ensureUpdated(deleted, 'subject');
    });
  }

  // -- Subject assignments ----------------------------------------------------

  @override
  Future<SubjectAssignment> addAssignment({
    required String classId,
    String? sectionId,
    required String subjectId,
    required String teacherId,
  }) {
    return _guard(() async {
      try {
        final row = await _client
            .from('subject_assignments')
            .insert(subjectAssignmentPayload(
              classId: classId,
              sectionId: sectionId,
              subjectId: subjectId,
              teacherId: teacherId,
            ))
            .select()
            .single();
        return subjectAssignmentFromJson(Map<String, dynamic>.from(row));
      } catch (e) {
        if (e is PostgrestException && e.code == '23505') {
          throw const DuplicateRecordException(
            urduMessage:
                'یہ مضمون اس کلاس کے لیے اسی استاد کو پہلے سے تفویض ہے۔',
            englishMessage: 'This subject is already assigned to this teacher '
                'for this class/section.',
          );
        }
        rethrow;
      }
    });
  }

  @override
  Future<void> deleteAssignment(String assignmentId) {
    return _guard(() async {
      final deleted = await _client
          .from('subject_assignments')
          .delete()
          .eq('id', assignmentId)
          .select('id');
      _ensureUpdated(deleted, 'subject assignment');
    });
  }

  // -- Promotion --------------------------------------------------------------

  @override
  Future<List<PromotionCandidate>> getPromotionCandidates({
    required String classId,
    String? sectionId,
  }) {
    return _guard(() async {
      var query = _client
          .from('students')
          .select('id, full_name, roll_number')
          .eq('class_id', classId);
      if (sectionId != null && sectionId.isNotEmpty) {
        query = query.eq('section_id', sectionId);
      }
      final rows = _rows(await query.order('roll_number', ascending: true));
      return rows
          .map((row) => PromotionCandidate(
                studentId: row['id']?.toString() ?? '',
                studentName: row['full_name']?.toString() ?? '',
                currentRollNumber: row['roll_number']?.toString() ?? '',
              ))
          .where((c) => c.studentId.isNotEmpty)
          .toList();
    });
  }

  @override
  Future<PromotionResult> promoteStudents({
    required List<PromotionCandidate> candidates,
    required SchoolClass targetClass,
    String? targetSectionId,
  }) {
    return _guard(() async {
      final client = _client;
      final candidateIds = candidates.map((c) => c.studentId).toSet();

      // One read of every student's roll + placement: decides which
      // rolls are taken in the target and which are taken anywhere
      // (roll numbers are globally unique since Phase 5).
      final allRows = _rows(await client
          .from('students')
          .select('id, roll_number, class_id, section_id'));
      final takenInTarget = <String>{};
      final takenEverywhere = <String>{};
      for (final row in allRows) {
        final id = row['id']?.toString() ?? '';
        if (candidateIds.contains(id)) continue;
        final roll = row['roll_number']?.toString().trim() ?? '';
        if (roll.isEmpty) continue;
        takenEverywhere.add(roll);
        final inTargetClass = row['class_id']?.toString() == targetClass.id;
        final inTargetSection = targetSectionId == null ||
            targetSectionId.isEmpty ||
            row['section_id']?.toString() == targetSectionId;
        if (inTargetClass && inTargetSection) {
          takenInTarget.add(roll);
        }
      }

      final assignments = assignPromotionRolls(
        candidates: candidates,
        takenRollsInTarget: takenInTarget,
        takenRollsEverywhere: takenEverywhere,
      );

      var moved = 0;
      var kept = 0;
      var reassigned = 0;
      final failed = <String>[];
      for (final assignment in assignments) {
        try {
          final updated = await client
              .from('students')
              .update({
                'class_id': targetClass.id,
                'section_id':
                    (targetSectionId == null || targetSectionId.isEmpty)
                        ? null
                        : targetSectionId,
                'grade_or_department': targetClass.name,
                'roll_number': assignment.newRollNumber,
              })
              .eq('id', assignment.studentId)
              .select('id');
          if ((updated as List).isEmpty) {
            failed.add(assignment.studentName);
            continue;
          }
          moved++;
          if (assignment.rollKept) {
            kept++;
          } else {
            reassigned++;
          }
        } catch (_) {
          // One student's failure (e.g. a roll race) must not strand
          // the rest of the class half-promoted without a report.
          failed.add(assignment.studentName);
        }
      }

      // Phase 7c audit (fire-and-forget, silent pre-SQL).
      AuditLogger.log(
        AuditActions.studentsPromoted,
        'class',
        entityId: targetClass.id,
        summary: 'Promoted $moved student(s) to ${targetClass.name}'
            '${failed.isEmpty ? '' : '; ${failed.length} failed'}',
      );
      return PromotionResult(
        movedCount: moved,
        rollsKeptCount: kept,
        rollsReassignedCount: reassigned,
        failedStudentNames: failed,
      );
    });
  }

  @override
  Future<Map<String, ({String? classId, String? sectionId})>>
      getStudentClassLinks() {
    return _guard(() async {
      final rows = _rows(await _client
          .from('students')
          .select('id, class_id, section_id')
          .not('class_id', 'is', null));
      return {
        for (final row in rows)
          if ((row['id']?.toString() ?? '').isNotEmpty)
            row['id'].toString(): (
              classId: row['class_id']?.toString(),
              sectionId: row['section_id']?.toString(),
            ),
      };
    });
  }

  /// An RLS-denied update/delete returns 0 rows with no PostgREST
  /// error; surface it as a failure instead of looking successful
  /// (same pattern as updateTeacherStatus).
  void _ensureUpdated(dynamic rows, String what) {
    if ((rows as List).isEmpty) {
      throw StateError(
        'The $what was not changed. You may not have permission to '
        'manage class structure (admin/principal only).',
      );
    }
  }
}
