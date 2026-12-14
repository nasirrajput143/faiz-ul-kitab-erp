import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/exams/domain/exam.dart';

/// Phase 6c exams data: exams, exam subjects, exam marks and the
/// configurable grading scale (supabase/phase6c_exams_hifz.sql).
///
/// Graceful degradation: before the SQL runs every method throws
/// [Phase6cSetupException] (Urdu setup message naming the file), so
/// the Exams screens show a setup state and portal widgets simply
/// hide themselves. Legacy `exam_results` are untouched by this
/// datasource.
///
/// RLS does the real enforcement (admin/principal manage, teacher
/// marks entry, accountant read, parent/student published-only own
/// marks); the role checks in the UI are presentation only.
abstract class ExamsRemoteDataSource {
  Future<List<Exam>> getExams();
  Future<Exam> createExam(Exam exam);
  Future<void> updateExam(Exam exam);
  Future<void> setExamPublished(String examId, bool published);

  /// Deletes an exam. Blocked (with an Urdu explanation) while any
  /// marks exist for it, so results are never cascade-deleted by
  /// accident — unpublish instead, or delete the marks first.
  Future<void> deleteExam(String examId);

  Future<List<ExamSubject>> getExamSubjects(String examId);
  Future<ExamSubject> addExamSubject(ExamSubject subject);
  Future<void> updateExamSubject(ExamSubject subject);

  /// Deletes an exam subject. Blocked while marks exist for it.
  Future<void> deleteExamSubject(String examSubjectId);

  Future<List<ExamMark>> getExamMarks(String examId);

  /// Upserts marks on the (exam_subject_id, roll_number) unique key,
  /// so re-saving a marks grid updates rows in place.
  Future<void> saveExamMarks(List<ExamMark> marks);

  /// Published-exam marks for one student (portal view). RLS already
  /// restricts parent/student to published + linked; the query also
  /// filters to published exams client-side so staff previews of the
  /// portal section match what families see.
  Future<({List<Exam> exams, List<ExamSubject> subjects, List<ExamMark> marks})>
      getPublishedResultsForStudent({
    required String rollNumber,
    String? studentId,
  });

  /// The institution grading scale (default when unset/pre-SQL).
  Future<GradingScale> getGradingScale();

  /// Saves the grading scale. Throws [Phase6cSetupException] before
  /// the SQL runs (the column does not exist yet).
  Future<void> saveGradingScale(GradingScale scale);
}

class ExamsRemoteDataSourceImpl implements ExamsRemoteDataSource {
  final SupabaseClientService? supabaseService;

  ExamsRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } catch (e) {
      if (isPhase6cSetupMissing(e)) {
        throw const Phase6cSetupException();
      }
      rethrow;
    }
  }

  List<Map<String, dynamic>> _rows(dynamic data) => (data as List)
      .map((item) => Map<String, dynamic>.from(item as Map))
      .toList();

  static String? _dateOnly(DateTime? date) => date == null
      ? null
      : '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';

  static Exam _examFromJson(Map<String, dynamic> json) => Exam(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        term: json['term']?.toString() ?? '',
        academicYear: json['academic_year']?.toString() ?? '',
        startDate: json['start_date'] == null
            ? null
            : DateTime.tryParse(json['start_date'].toString()),
        endDate: json['end_date'] == null
            ? null
            : DateTime.tryParse(json['end_date'].toString()),
        isPublished: json['is_published'] as bool? ?? false,
      );

  static Map<String, dynamic> _examToJson(Exam exam) => {
        'name': exam.name.trim(),
        'term': exam.term.trim().isEmpty ? null : exam.term.trim(),
        'academic_year':
            exam.academicYear.trim().isEmpty ? null : exam.academicYear.trim(),
        'start_date': _dateOnly(exam.startDate),
        'end_date': _dateOnly(exam.endDate),
        'is_published': exam.isPublished,
      };

  static ExamSubject _subjectFromJson(Map<String, dynamic> json) => ExamSubject(
        id: json['id']?.toString() ?? '',
        examId: json['exam_id']?.toString() ?? '',
        classId: _nullable(json['class_id']),
        className: json['class_name']?.toString() ?? '',
        subjectId: _nullable(json['subject_id']),
        subjectName: json['subject_name']?.toString() ?? '',
        totalMarks: (json['total_marks'] as num?)?.toDouble() ?? 100,
        passMarks: (json['pass_marks'] as num?)?.toDouble() ?? 33,
      );

  static Map<String, dynamic> _subjectToJson(ExamSubject subject) => {
        'exam_id': subject.examId,
        'class_id': isUuidValue(subject.classId ?? '') ? subject.classId : null,
        'class_name':
            subject.className.trim().isEmpty ? null : subject.className.trim(),
        'subject_id':
            isUuidValue(subject.subjectId ?? '') ? subject.subjectId : null,
        'subject_name': subject.subjectName.trim(),
        'total_marks': subject.totalMarks,
        'pass_marks': subject.passMarks,
      };

  static ExamMark _markFromJson(Map<String, dynamic> json) => ExamMark(
        id: json['id']?.toString() ?? '',
        examId: json['exam_id']?.toString() ?? '',
        examSubjectId: json['exam_subject_id']?.toString() ?? '',
        studentId: _nullable(json['student_id']),
        studentName: json['student_name']?.toString() ?? '',
        rollNumber: json['roll_number']?.toString() ?? '',
        obtainedMarks: (json['obtained_marks'] as num?)?.toDouble(),
        isAbsent: json['is_absent'] as bool? ?? false,
        remarks: json['remarks']?.toString() ?? '',
      );

  static String? _nullable(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  @override
  Future<List<Exam>> getExams() {
    return _guard(() async {
      final data = await _client
          .from('exams')
          .select()
          .order('start_date', ascending: false)
          .order('created_at', ascending: false);
      return _rows(data).map(_examFromJson).toList();
    });
  }

  @override
  Future<Exam> createExam(Exam exam) {
    return _guard(() async {
      final row = await _client
          .from('exams')
          .insert(_examToJson(exam))
          .select()
          .single();
      return _examFromJson(Map<String, dynamic>.from(row));
    });
  }

  @override
  Future<void> updateExam(Exam exam) {
    return _guard(() async {
      final updated = await _client
          .from('exams')
          .update(_examToJson(exam))
          .eq('id', exam.id)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
            'Exam was not updated. You may not have permission to edit it.');
      }
    });
  }

  @override
  Future<void> setExamPublished(String examId, bool published) {
    return _guard(() async {
      final updated = await _client
          .from('exams')
          .update({'is_published': published})
          .eq('id', examId)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
            'Exam was not updated. Only admin/principal can publish.');
      }
      // Phase 7c audit (fire-and-forget, silent pre-SQL).
      AuditLogger.log(
        published
            ? AuditActions.examPublished
            : AuditActions.examUnpublished,
        'exam',
        entityId: examId,
        summary: published
            ? 'Published exam results'
            : 'Unpublished exam results (hidden from families)',
      );
    });
  }

  @override
  Future<void> deleteExam(String examId) {
    return _guard(() async {
      final marks = await _client
          .from('exam_marks')
          .select('id')
          .eq('exam_id', examId)
          .limit(1);
      if ((marks as List).isNotEmpty) {
        throw const UserFacingException(
          urduMessage:
              'اس امتحان کے نمبرات درج ہیں، اس لیے امتحان حذف نہیں کیا جا سکتا۔ '
              'نتائج چھپانے کے لیے امتحان کو غیر شائع (unpublish) کر دیں۔',
          englishMessage:
              'This exam has entered marks, so it cannot be deleted. '
              'Unpublish it to hide the results instead.',
        );
      }
      final deleted =
          await _client.from('exams').delete().eq('id', examId).select('id');
      if ((deleted as List).isEmpty) {
        throw StateError(
            'Exam was not deleted. You may not have permission to delete it.');
      }
    });
  }

  @override
  Future<List<ExamSubject>> getExamSubjects(String examId) {
    return _guard(() async {
      final data = await _client
          .from('exam_subjects')
          .select()
          .eq('exam_id', examId)
          .order('class_name', ascending: true)
          .order('subject_name', ascending: true);
      return _rows(data).map(_subjectFromJson).toList();
    });
  }

  @override
  Future<ExamSubject> addExamSubject(ExamSubject subject) {
    return _guard(() async {
      final row = await _client
          .from('exam_subjects')
          .insert(_subjectToJson(subject))
          .select()
          .single();
      return _subjectFromJson(Map<String, dynamic>.from(row));
    });
  }

  @override
  Future<void> updateExamSubject(ExamSubject subject) {
    return _guard(() async {
      final updated = await _client
          .from('exam_subjects')
          .update(_subjectToJson(subject))
          .eq('id', subject.id)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
            'Exam subject was not updated. You may not have permission.');
      }
    });
  }

  @override
  Future<void> deleteExamSubject(String examSubjectId) {
    return _guard(() async {
      final marks = await _client
          .from('exam_marks')
          .select('id')
          .eq('exam_subject_id', examSubjectId)
          .limit(1);
      if ((marks as List).isNotEmpty) {
        throw const UserFacingException(
          urduMessage:
              'اس مضمون کے نمبرات درج ہیں، اس لیے مضمون حذف نہیں کیا جا سکتا۔',
          englishMessage:
              'Marks are entered for this subject, so it cannot be deleted.',
        );
      }
      final deleted = await _client
          .from('exam_subjects')
          .delete()
          .eq('id', examSubjectId)
          .select('id');
      if ((deleted as List).isEmpty) {
        throw StateError(
            'Exam subject was not deleted. You may not have permission.');
      }
    });
  }

  @override
  Future<List<ExamMark>> getExamMarks(String examId) {
    return _guard(() async {
      final data = await _client
          .from('exam_marks')
          .select()
          .eq('exam_id', examId)
          .order('roll_number', ascending: true);
      return _rows(data).map(_markFromJson).toList();
    });
  }

  @override
  Future<void> saveExamMarks(List<ExamMark> marks) {
    return _guard(() async {
      if (marks.isEmpty) return;
      final payload = [
        for (final mark in marks)
          {
            'exam_id': mark.examId,
            'exam_subject_id': mark.examSubjectId,
            'student_id':
                isUuidValue(mark.studentId ?? '') ? mark.studentId : null,
            'student_name': mark.studentName.trim().isEmpty
                ? null
                : mark.studentName.trim(),
            'roll_number': mark.rollNumber.trim(),
            'obtained_marks': mark.isAbsent ? null : mark.obtainedMarks,
            'is_absent': mark.isAbsent,
            'remarks': mark.remarks.trim().isEmpty ? null : mark.remarks.trim(),
          },
      ];
      // The unique index is on (exam_subject_id, lower(btrim(roll))),
      // an expression index PostgREST cannot target with onConflict.
      // Upsert in two steps instead: update existing rows by id/lookup,
      // insert the rest. Lookup first so re-saving a grid is exact.
      final subjectIds = marks.map((m) => m.examSubjectId).toSet().toList();
      final existing = await _client
          .from('exam_marks')
          .select('id, exam_subject_id, roll_number')
          .inFilter('exam_subject_id', subjectIds);
      final existingIdByKey = <String, String>{
        for (final row in _rows(existing))
          '${row['exam_subject_id']}|${examRollKey(row['roll_number']?.toString() ?? '')}':
              row['id']?.toString() ?? '',
      };
      final inserts = <Map<String, dynamic>>[];
      for (final row in payload) {
        final key =
            '${row['exam_subject_id']}|${examRollKey(row['roll_number'] as String)}';
        final existingId = existingIdByKey[key];
        if (existingId != null && existingId.isNotEmpty) {
          await _client.from('exam_marks').update(row).eq('id', existingId);
        } else {
          inserts.add(row);
        }
      }
      if (inserts.isNotEmpty) {
        await _client.from('exam_marks').insert(inserts);
      }
    });
  }

  @override
  Future<({List<Exam> exams, List<ExamSubject> subjects, List<ExamMark> marks})>
      getPublishedResultsForStudent({
    required String rollNumber,
    String? studentId,
  }) {
    return _guard(() async {
      final exams = (await getExams()).where((e) => e.isPublished).toList();
      if (exams.isEmpty) {
        return (
          exams: <Exam>[],
          subjects: <ExamSubject>[],
          marks: <ExamMark>[]
        );
      }
      final examIds = exams.map((e) => e.id).toList();
      // Marks for this student by student_id AND by roll number
      // (marks entered before the student row was linked carry only
      // the roll). RLS still fences parent/student to their linked
      // child; results are merged and de-duplicated by id.
      final byId = <String, ExamMark>{};
      if (studentId != null && isUuidValue(studentId)) {
        final data = await _client
            .from('exam_marks')
            .select()
            .inFilter('exam_id', examIds)
            .eq('student_id', studentId);
        for (final mark in _rows(data).map(_markFromJson)) {
          byId[mark.id] = mark;
        }
      }
      if (rollNumber.trim().isNotEmpty) {
        final data = await _client
            .from('exam_marks')
            .select()
            .inFilter('exam_id', examIds)
            .ilike('roll_number', rollNumber.trim());
        // ilike treats %/_ as wildcards; keep exact normalised rolls.
        for (final mark in _rows(data).map(_markFromJson)) {
          if (examRollKey(mark.rollNumber) == examRollKey(rollNumber)) {
            byId[mark.id] = mark;
          }
        }
      }
      var marks = publishedOnlyMarks(byId.values.toList(), exams);
      if (marks.isEmpty) {
        return (
          exams: <Exam>[],
          subjects: <ExamSubject>[],
          marks: <ExamMark>[]
        );
      }
      final subjectData = await _client
          .from('exam_subjects')
          .select()
          .inFilter('id', marks.map((m) => m.examSubjectId).toSet().toList());
      final subjects = _rows(subjectData).map(_subjectFromJson).toList();
      final examIdsWithMarks = marks.map((m) => m.examId).toSet();
      return (
        exams: exams.where((e) => examIdsWithMarks.contains(e.id)).toList(),
        subjects: subjects,
        marks: marks,
      );
    });
  }

  @override
  Future<GradingScale> getGradingScale() async {
    try {
      final row = await _client
          .from('institution_settings')
          .select('grading_scale')
          .limit(1)
          .maybeSingle();
      return GradingScale.fromJson(row?['grading_scale']);
    } catch (e) {
      // Pre-SQL (no column) or offline: the default scale applies.
      // Grading must never break a results screen.
      if (isPhase6cSetupMissing(e)) return GradingScale.defaultScale;
      return GradingScale.defaultScale;
    }
  }

  @override
  Future<void> saveGradingScale(GradingScale scale) {
    return _guard(() async {
      final existing = await _client
          .from('institution_settings')
          .select('id')
          .limit(1)
          .maybeSingle();
      final existingId = existing?['id'];
      if (existingId != null) {
        final updated = await _client
            .from('institution_settings')
            .update({'grading_scale': scale.toJson()})
            .eq('id', existingId)
            .select('id');
        if ((updated as List).isEmpty) {
          throw StateError(
              'Grading scale was not saved. Only admin/principal can change it.');
        }
      } else {
        await _client
            .from('institution_settings')
            .insert({'grading_scale': scale.toJson()});
      }
    });
  }
}
