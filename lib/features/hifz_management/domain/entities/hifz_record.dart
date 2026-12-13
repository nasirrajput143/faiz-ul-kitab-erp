import 'package:equatable/equatable.dart';

enum HifzGrade { mumtaz, jayyidJiddan, jayyid, maqbool }

class HifzRecord extends Equatable {
  final String id;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final int currentPara; // 1 to 30
  final String sabaq; // Daily new lesson description/lines
  final String sabqi; // Recent revision para
  final String manzil; // Old revision para
  final HifzGrade grade;
  final DateTime recordDate;
  final String teacherRemarks;
  final bool isCompletedHafiz;
  final DateTime? completionDate;
  final int totalParasCompleted;

  const HifzRecord({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    required this.currentPara,
    required this.sabaq,
    required this.sabqi,
    required this.manzil,
    required this.grade,
    required this.recordDate,
    this.teacherRemarks = '',
    this.isCompletedHafiz = false,
    this.completionDate,
    this.totalParasCompleted = 1,
  });

  @override
  List<Object?> get props => [
        id,
        studentId,
        studentName,
        rollNumber,
        currentPara,
        sabaq,
        sabqi,
        manzil,
        grade,
        recordDate,
        teacherRemarks,
        isCompletedHafiz,
        completionDate,
        totalParasCompleted,
      ];
}

/// Thrown AFTER a Hifz record was saved successfully but its teacher
/// remarks could not be stored because the `teacher_remarks` column
/// does not exist yet (Phase 3 SQL not run). The record itself is
/// saved; only the remarks were dropped, and [message] says so. The
/// bloc turns this into a success message carrying the notice instead
/// of an error, so the teacher is not told the save failed.
class HifzRemarksNotSavedException implements Exception {
  final String message;

  const HifzRemarksNotSavedException([
    this.message = 'Hifz record saved, but teacher remarks were not '
        'stored: run supabase/phase3_parent_links.sql in the Supabase '
        'SQL Editor to enable remarks, then save the remarks again.',
  ]);

  @override
  String toString() => message;
}
