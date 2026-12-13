import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';

/// Phase 6c exams depth: real exams with subjects and marks, replacing
/// the flat legacy `exam_results` rows for new data (legacy rows stay
/// readable exactly as before). Tables are created by
/// supabase/phase6c_exams_hifz.sql; before it runs the Exams screens
/// show an Urdu setup state and nothing else changes.

class Exam extends Equatable {
  final String id;
  final String name;
  final String term;
  final String academicYear;
  final DateTime? startDate;
  final DateTime? endDate;

  /// Parent/student portals only ever see published exams (enforced
  /// again by RLS; the app-side filter below mirrors it for tests and
  /// for staff previews).
  final bool isPublished;

  const Exam({
    required this.id,
    required this.name,
    this.term = '',
    this.academicYear = '',
    this.startDate,
    this.endDate,
    this.isPublished = false,
  });

  Exam copyWith({
    String? name,
    String? term,
    String? academicYear,
    DateTime? startDate,
    DateTime? endDate,
    bool? isPublished,
  }) {
    return Exam(
      id: id,
      name: name ?? this.name,
      term: term ?? this.term,
      academicYear: academicYear ?? this.academicYear,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isPublished: isPublished ?? this.isPublished,
    );
  }

  /// "Mid-Term • Term 1 • 1447-1448 AH" style label for headers/PDFs.
  String get displayTitle {
    final parts = [
      name.trim(),
      if (term.trim().isNotEmpty) term.trim(),
      if (academicYear.trim().isNotEmpty) academicYear.trim(),
    ];
    return parts.join(' • ');
  }

  @override
  List<Object?> get props =>
      [id, name, term, academicYear, startDate, endDate, isPublished];
}

/// One subject of one exam for one class (class_id when Phase 6a
/// structure exists, class_name text fallback otherwise).
class ExamSubject extends Equatable {
  final String id;
  final String examId;
  final String? classId;
  final String className;
  final String? subjectId;
  final String subjectName;
  final double totalMarks;
  final double passMarks;

  const ExamSubject({
    required this.id,
    required this.examId,
    this.classId,
    this.className = '',
    this.subjectId,
    required this.subjectName,
    this.totalMarks = 100,
    this.passMarks = 33,
  });

  @override
  List<Object?> get props => [
        id,
        examId,
        classId,
        className,
        subjectId,
        subjectName,
        totalMarks,
        passMarks,
      ];
}

/// One student's marks in one exam subject. [obtainedMarks] is null
/// when not entered yet (or when [isAbsent]).
class ExamMark extends Equatable {
  final String id;
  final String examId;
  final String examSubjectId;
  final String? studentId;
  final String studentName;
  final String rollNumber;
  final double? obtainedMarks;
  final bool isAbsent;
  final String remarks;

  const ExamMark({
    this.id = '',
    required this.examId,
    required this.examSubjectId,
    this.studentId,
    this.studentName = '',
    required this.rollNumber,
    this.obtainedMarks,
    this.isAbsent = false,
    this.remarks = '',
  });

  /// Marks counted toward totals: absent / not-entered count as 0.
  double get countedMarks => isAbsent ? 0 : (obtainedMarks ?? 0);

  bool get isEntered => isAbsent || obtainedMarks != null;

  @override
  List<Object?> get props => [
        id,
        examId,
        examSubjectId,
        studentId,
        studentName,
        rollNumber,
        obtainedMarks,
        isAbsent,
        remarks,
      ];
}

/// A student on a class roster, for marks entry / result sheets.
/// [sectionName] is null when section data is unavailable (pre-6a or
/// unassigned) — section positions are then simply not shown.
class ExamRosterStudent extends Equatable {
  final String? studentId;
  final String name;
  final String rollNumber;
  final String? sectionName;

  const ExamRosterStudent({
    this.studentId,
    required this.name,
    required this.rollNumber,
    this.sectionName,
  });

  @override
  List<Object?> get props => [studentId, name, rollNumber, sectionName];
}

// ---------------------------------------------------------------------------
// Pure logic (unit-tested; no backend involved)
// ---------------------------------------------------------------------------

/// Normalised roll key, matching the SQL unique index
/// (case-/space-insensitive).
String examRollKey(String rollNumber) => rollNumber.trim().toLowerCase();

/// Validates one marks-entry cell. Returns an error message, or null
/// when [text] is acceptable: blank = not entered yet (allowed),
/// otherwise a number between 0 and [totalMarks] inclusive. Absent
/// students skip numeric validation.
String? validateMarksText(String text, double totalMarks,
    {bool isAbsent = false}) {
  if (isAbsent) return null;
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  final value = double.tryParse(trimmed.replaceAll(',', ''));
  if (value == null) return 'Enter a number / نمبر درج کریں';
  if (value < 0) return 'Marks cannot be negative / نمبر منفی نہیں ہو سکتے';
  if (value > totalMarks) {
    return 'Marks cannot exceed total (${_fmtNum(totalMarks)}) / '
        'نمبر کل نمبروں سے زیادہ نہیں ہو سکتے';
  }
  return null;
}

String _fmtNum(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';

/// Whether [role] may see [exam] in a list: staff see everything,
/// parent/student only published exams. Mirrors the RLS policies.
bool examVisibleToRole(Exam exam, UserRole? role) {
  switch (role) {
    case UserRole.admin:
    case UserRole.principal:
    case UserRole.teacher:
    case UserRole.accountant:
      return true;
    case UserRole.parent:
    case UserRole.student:
      return exam.isPublished;
    case null:
      return false;
  }
}

/// [exams] filtered to what [role] may see (published-only for
/// parent/student).
List<Exam> visibleExamsForRole(List<Exam> exams, UserRole? role) =>
    exams.where((e) => examVisibleToRole(e, role)).toList();

/// Marks belonging to published exams only — the portal view. Staff
/// screens pass everything through unfiltered instead.
List<ExamMark> publishedOnlyMarks(List<ExamMark> marks, List<Exam> exams) {
  final publishedIds = {
    for (final exam in exams)
      if (exam.isPublished) exam.id,
  };
  return marks.where((m) => publishedIds.contains(m.examId)).toList();
}

/// One student's row on a result sheet.
class ResultSheetRow extends Equatable {
  final ExamRosterStudent student;

  /// examSubjectId -> mark row (only subjects with an entered row).
  final Map<String, ExamMark> marksBySubjectId;
  final double totalMarks;
  final double obtainedMarks;
  final double percentage;
  final String grade;

  /// False when any subject is absent, below its pass marks, or not
  /// entered yet.
  final bool isPass;

  /// True when at least one subject has no entered mark.
  final bool hasMissingMarks;

  /// Dense-rank position in the class (1, 2, 2, 3). Null when the
  /// student has no entered marks at all.
  final int? position;

  /// Dense-rank position inside the student's section, when section
  /// data is present for the class.
  final int? sectionPosition;

  const ResultSheetRow({
    required this.student,
    required this.marksBySubjectId,
    required this.totalMarks,
    required this.obtainedMarks,
    required this.percentage,
    required this.grade,
    required this.isPass,
    required this.hasMissingMarks,
    this.position,
    this.sectionPosition,
  });

  ResultSheetRow withPositions({int? position, int? sectionPosition}) {
    return ResultSheetRow(
      student: student,
      marksBySubjectId: marksBySubjectId,
      totalMarks: totalMarks,
      obtainedMarks: obtainedMarks,
      percentage: percentage,
      grade: grade,
      isPass: isPass,
      hasMissingMarks: hasMissingMarks,
      position: position ?? this.position,
      sectionPosition: sectionPosition ?? this.sectionPosition,
    );
  }

  @override
  List<Object?> get props => [
        student,
        marksBySubjectId,
        totalMarks,
        obtainedMarks,
        percentage,
        grade,
        isPass,
        hasMissingMarks,
        position,
        sectionPosition,
      ];
}

/// Dense ranks for [values] (higher is better): equal values share a
/// rank and the next rank increments by one (1, 2, 2, 3). Values are
/// compared after rounding to 2 decimals so 79.999999 vs 80.0 float
/// noise does not split a tie. Returns ranks aligned with [values].
List<int> denseRanks(List<double> values) {
  final distinct = values.map((v) => (v * 100).round()).toSet().toList()
    ..sort((a, b) => b.compareTo(a));
  final rankByValue = {
    for (var i = 0; i < distinct.length; i++) distinct[i]: i + 1,
  };
  return [for (final v in values) rankByValue[(v * 100).round()]!];
}

/// Builds the result sheet for one exam + class.
///
/// [subjects] are the exam subjects for the class; [marks] every mark
/// row for those subjects; [roster] the class students. Students who
/// have marks but are not on the roster (left the class, roll typed
/// by hand) are included too, so no entered mark disappears.
/// Percentage uses the full subject totals as denominator; absent /
/// missing subjects count 0 obtained. Rows are sorted by percentage
/// descending, then roll number. Positions are dense ranks over
/// students with at least one entered mark.
List<ResultSheetRow> buildResultSheet({
  required List<ExamSubject> subjects,
  required List<ExamMark> marks,
  required List<ExamRosterStudent> roster,
  GradingScale scale = GradingScale.defaultScale,
}) {
  final subjectIds = subjects.map((s) => s.id).toSet();
  final relevantMarks =
      marks.where((m) => subjectIds.contains(m.examSubjectId)).toList();

  // Roster first (authoritative name/section), then mark-only students.
  final studentsByRoll = <String, ExamRosterStudent>{};
  for (final student in roster) {
    studentsByRoll[examRollKey(student.rollNumber)] = student;
  }
  for (final mark in relevantMarks) {
    studentsByRoll.putIfAbsent(
      examRollKey(mark.rollNumber),
      () => ExamRosterStudent(
        studentId: mark.studentId,
        name: mark.studentName,
        rollNumber: mark.rollNumber,
      ),
    );
  }

  final totalMarks = subjects.fold<double>(0, (sum, s) => sum + s.totalMarks);
  final rows = <ResultSheetRow>[];
  for (final student in studentsByRoll.values) {
    final own = relevantMarks
        .where(
            (m) => examRollKey(m.rollNumber) == examRollKey(student.rollNumber))
        .toList();
    final bySubject = {for (final m in own) m.examSubjectId: m};
    final obtained = own.fold<double>(0, (sum, m) => sum + m.countedMarks);
    final percentage = totalMarks > 0 ? (obtained / totalMarks) * 100 : 0.0;
    var isPass = subjects.isNotEmpty;
    var hasMissing = false;
    for (final subject in subjects) {
      final mark = bySubject[subject.id];
      if (mark == null || !mark.isEntered) {
        hasMissing = true;
        isPass = false;
      } else if (mark.isAbsent || mark.countedMarks < subject.passMarks) {
        isPass = false;
      }
    }
    rows.add(ResultSheetRow(
      student: student,
      marksBySubjectId: bySubject,
      totalMarks: totalMarks,
      obtainedMarks: obtained,
      percentage: percentage,
      grade: scale.gradeFor(percentage),
      isPass: isPass,
      hasMissingMarks: hasMissing,
    ));
  }

  rows.sort((a, b) {
    final byPct = b.percentage.compareTo(a.percentage);
    if (byPct != 0) return byPct;
    return a.student.rollNumber
        .toLowerCase()
        .compareTo(b.student.rollNumber.toLowerCase());
  });

  // Class positions over students with any entered mark.
  final ranked = rows.where((r) => r.marksBySubjectId.isNotEmpty).toList();
  final classRanks = denseRanks([for (final r in ranked) r.percentage]);
  final positionByRoll = <String, int>{
    for (var i = 0; i < ranked.length; i++)
      examRollKey(ranked[i].student.rollNumber): classRanks[i],
  };

  // Section positions, only when at least one ranked student carries
  // section data.
  final sectionPositionByRoll = <String, int>{};
  final sections = <String, List<ResultSheetRow>>{};
  for (final row in ranked) {
    final section = row.student.sectionName?.trim() ?? '';
    if (section.isNotEmpty) {
      sections.putIfAbsent(section.toLowerCase(), () => []).add(row);
    }
  }
  for (final group in sections.values) {
    final ranks = denseRanks([for (final r in group) r.percentage]);
    for (var i = 0; i < group.length; i++) {
      sectionPositionByRoll[examRollKey(group[i].student.rollNumber)] =
          ranks[i];
    }
  }

  return [
    for (final row in rows)
      row.withPositions(
        position: positionByRoll[examRollKey(row.student.rollNumber)],
        sectionPosition:
            sectionPositionByRoll[examRollKey(row.student.rollNumber)],
      ),
  ];
}

/// Subject-wise pass check for one mark (absent / missing = fail).
bool markIsPass(ExamMark? mark, ExamSubject subject) {
  if (mark == null || !mark.isEntered || mark.isAbsent) return false;
  return mark.countedMarks >= subject.passMarks;
}

/// Percentage for one mark against its subject total (0 when absent /
/// missing / total is 0).
double markPercentage(ExamMark? mark, ExamSubject subject) {
  if (mark == null || subject.totalMarks <= 0) return 0;
  return (mark.countedMarks / subject.totalMarks) * 100;
}
