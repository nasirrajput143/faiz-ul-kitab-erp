import 'package:equatable/equatable.dart';

/// Phase 6a structure entities: academic years, classes, sections,
/// subjects and subject assignments. These replace the free-text
/// `students.grade_or_department` as the source of truth for "which
/// class is this student in", while that text column stays synced to
/// the class name so older screens/reports keep working.

class AcademicYear extends Equatable {
  final String id;
  final String name;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool isCurrent;

  const AcademicYear({
    required this.id,
    required this.name,
    this.startDate,
    this.endDate,
    this.isCurrent = false,
  });

  @override
  List<Object?> get props => [id, name, startDate, endDate, isCurrent];
}

class SchoolClass extends Equatable {
  final String id;
  final String name;

  /// Display/promotion ordering (e.g. Nazra 1, Hifz 2, Dars 3...).
  final int levelOrder;
  final String? academicYearId;

  const SchoolClass({
    required this.id,
    required this.name,
    this.levelOrder = 0,
    this.academicYearId,
  });

  @override
  List<Object?> get props => [id, name, levelOrder, academicYearId];
}

class ClassSection extends Equatable {
  final String id;
  final String classId;
  final String name;

  /// teachers.id of the class teacher (نگران استاد), if assigned.
  final String? classTeacherId;
  final int? capacity;

  const ClassSection({
    required this.id,
    required this.classId,
    required this.name,
    this.classTeacherId,
    this.capacity,
  });

  @override
  List<Object?> get props => [id, classId, name, classTeacherId, capacity];
}

class Subject extends Equatable {
  final String id;
  final String name;
  final String? code;

  const Subject({required this.id, required this.name, this.code});

  @override
  List<Object?> get props => [id, name, code];
}

/// Which teacher teaches which subject to which class. A null
/// [sectionId] means the whole class (all sections).
class SubjectAssignment extends Equatable {
  final String id;
  final String classId;
  final String? sectionId;
  final String subjectId;
  final String teacherId;

  const SubjectAssignment({
    required this.id,
    required this.classId,
    this.sectionId,
    required this.subjectId,
    required this.teacherId,
  });

  @override
  List<Object?> get props => [id, classId, sectionId, subjectId, teacherId];
}

/// Everything the structure screens/pickers need, loaded in one go.
class StructureSnapshot extends Equatable {
  final List<AcademicYear> academicYears;
  final List<SchoolClass> classes;
  final List<ClassSection> sections;
  final List<Subject> subjects;
  final List<SubjectAssignment> assignments;

  const StructureSnapshot({
    this.academicYears = const [],
    this.classes = const [],
    this.sections = const [],
    this.subjects = const [],
    this.assignments = const [],
  });

  AcademicYear? get currentYear {
    for (final year in academicYears) {
      if (year.isCurrent) return year;
    }
    return null;
  }

  List<ClassSection> sectionsForClass(String? classId) {
    if (classId == null) return const [];
    return sections.where((s) => s.classId == classId).toList();
  }

  SchoolClass? classById(String? id) {
    if (id == null) return null;
    for (final c in classes) {
      if (c.id == id) return c;
    }
    return null;
  }

  ClassSection? sectionById(String? id) {
    if (id == null) return null;
    for (final s in sections) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  List<Object?> get props =>
      [academicYears, classes, sections, subjects, assignments];
}

// ---------------------------------------------------------------------------
// Pure helpers (unit-tested; no backend involved)
// ---------------------------------------------------------------------------

/// Normalised identity key for a roll number, matching the Phase 5
/// unique index (case- and space-insensitive).
String rollNumberKey(String rollNumber) => rollNumber.trim().toLowerCase();

/// Distinct class names implied by existing free-text grade/department
/// values — the app-side mirror of the phase6a SQL backfill, used to
/// preview/test what the backfill will create. Blank values are
/// dropped, duplicates collapse case-/space-insensitively (first
/// spelling wins), result is sorted for stable display.
List<String> distinctClassNamesFromGrades(Iterable<String?> grades) {
  final seen = <String>{};
  final names = <String>[];
  for (final raw in grades) {
    final name = raw?.trim() ?? '';
    if (name.isEmpty) continue;
    if (seen.add(name.toLowerCase())) names.add(name);
  }
  names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return names;
}

/// One student being promoted, with the roll they currently hold.
class PromotionCandidate extends Equatable {
  final String studentId;
  final String studentName;
  final String currentRollNumber;

  const PromotionCandidate({
    required this.studentId,
    required this.studentName,
    required this.currentRollNumber,
  });

  @override
  List<Object?> get props => [studentId, studentName, currentRollNumber];
}

/// The roll a promoted student ends up with.
class PromotionAssignment extends Equatable {
  final String studentId;
  final String studentName;
  final String previousRollNumber;
  final String newRollNumber;

  /// True when the student kept their existing roll number.
  final bool rollKept;

  const PromotionAssignment({
    required this.studentId,
    required this.studentName,
    required this.previousRollNumber,
    required this.newRollNumber,
    required this.rollKept,
  });

  @override
  List<Object?> get props =>
      [studentId, studentName, previousRollNumber, newRollNumber, rollKept];
}

/// Splits a roll number into its non-numeric prefix and trailing
/// number: 'FK-104' -> ('FK-', 104), '104' -> ('', 104),
/// 'A-1-B' -> ('A-1-B', null).
(String, int?) splitRollNumber(String rollNumber) {
  final trimmed = rollNumber.trim();
  final match = RegExp(r'^(.*?)(\d+)$').firstMatch(trimmed);
  if (match == null) return (trimmed, null);
  return (match.group(1)!, int.parse(match.group(2)!));
}

/// Pure promotion roll assignment.
///
/// A student keeps their roll number when it is free in the target
/// class/section. [takenRollsInTarget] holds the rolls of students
/// already in the target who are NOT part of this promotion (so a
/// whole-class move never collides with itself). When the roll is
/// taken there — possible with legacy duplicate rolls from before the
/// Phase 5 unique index — the student gets the next free roll: same
/// prefix as their old roll, numbered above every taken/assigned roll
/// with that prefix. [takenRollsEverywhere] (rolls of all other
/// students) is also avoided for generated rolls, because the Phase 5
/// index makes roll numbers globally unique. Rolls without a trailing
/// number get '-2', '-3', ... appended until free.
///
/// Candidates are processed in the given order; earlier candidates win
/// a contested roll. Blank candidate rolls are treated as taken (a
/// fresh roll is generated from the target's numbering, or '1' when
/// the target is empty).
List<PromotionAssignment> assignPromotionRolls({
  required List<PromotionCandidate> candidates,
  required Set<String> takenRollsInTarget,
  Set<String> takenRollsEverywhere = const {},
}) {
  final takenInTarget = takenRollsInTarget.map(rollNumberKey).toSet();
  final takenEverywhere = takenRollsEverywhere.map(rollNumberKey).toSet();
  final assigned = <String>{};
  final assignments = <PromotionAssignment>[];

  bool isFreeForGeneration(String roll) {
    final key = rollNumberKey(roll);
    return !takenInTarget.contains(key) &&
        !takenEverywhere.contains(key) &&
        !assigned.contains(key);
  }

  String nextFreeRoll(String currentRoll) {
    final (prefix, number) = splitRollNumber(currentRoll);
    if (number == null) {
      // No trailing number (or blank): append -2, -3, ... to the old
      // roll; for a blank roll start from plain numbering.
      final base = currentRoll.trim();
      if (base.isEmpty) {
        var n = 1;
        while (!isFreeForGeneration('$n')) {
          n++;
        }
        return '$n';
      }
      var suffix = 2;
      while (!isFreeForGeneration('$base-$suffix')) {
        suffix++;
      }
      return '$base-$suffix';
    }
    // Start above the highest taken/assigned number with this prefix,
    // and never below the student's own number + 1.
    var next = number + 1;
    for (final roll in [
      ...takenRollsInTarget,
      ...takenRollsEverywhere,
      ...assigned,
    ]) {
      final (takenPrefix, takenNumber) = splitRollNumber(roll);
      if (takenNumber != null &&
          takenPrefix.trim().toLowerCase() == prefix.trim().toLowerCase() &&
          takenNumber >= next) {
        next = takenNumber + 1;
      }
    }
    while (!isFreeForGeneration('$prefix$next')) {
      next++;
    }
    return '$prefix$next';
  }

  for (final candidate in candidates) {
    final current = candidate.currentRollNumber.trim();
    final key = rollNumberKey(current);
    final canKeep = current.isNotEmpty &&
        !takenInTarget.contains(key) &&
        !assigned.contains(key);
    final newRoll = canKeep ? current : nextFreeRoll(current);
    assigned.add(rollNumberKey(newRoll));
    assignments.add(PromotionAssignment(
      studentId: candidate.studentId,
      studentName: candidate.studentName,
      previousRollNumber: current,
      newRollNumber: newRoll,
      rollKept: canKeep,
    ));
  }
  return assignments;
}

/// Outcome of a bulk promotion, for the report shown to the user.
class PromotionResult extends Equatable {
  final int movedCount;
  final int rollsKeptCount;
  final int rollsReassignedCount;

  /// Names of students whose update failed (they stay in the source).
  final List<String> failedStudentNames;

  const PromotionResult({
    required this.movedCount,
    required this.rollsKeptCount,
    required this.rollsReassignedCount,
    this.failedStudentNames = const [],
  });

  @override
  List<Object?> get props =>
      [movedCount, rollsKeptCount, rollsReassignedCount, failedStudentNames];
}
