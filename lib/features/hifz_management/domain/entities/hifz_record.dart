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

  // Phase 6c structured fields (columns added by
  // supabase/phase6c_exams_hifz.sql). All optional and ADDITIONAL to
  // the free-text sabaq/sabqi/manzil above, which keep working as
  // before. Pre-SQL saves retry without these and tell the teacher.
  final String? sabaqSurah;
  final int? sabaqAyahFrom;
  final int? sabaqAyahTo;
  final int? sabqiPara;
  final int? manzilPara;
  final int? ghaltiCount;
  final String? sabaqGrade;
  final String? sabqiGrade;
  final String? manzilGrade;
  final int? targetPara;
  final DateTime? targetDate;

  /// 'daily' (default) or 'para_test'.
  final String recordType;

  /// Nazra track: 'qaida' / 'nazra' / 'tajweed', plus para/page.
  final String? nazraLevel;
  final int? nazraPara;
  final int? nazraPage;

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
    this.sabaqSurah,
    this.sabaqAyahFrom,
    this.sabaqAyahTo,
    this.sabqiPara,
    this.manzilPara,
    this.ghaltiCount,
    this.sabaqGrade,
    this.sabqiGrade,
    this.manzilGrade,
    this.targetPara,
    this.targetDate,
    this.recordType = 'daily',
    this.nazraLevel,
    this.nazraPara,
    this.nazraPage,
  });

  /// True when any structured Phase 6c value is set — used to decide
  /// whether a pre-SQL save actually dropped information.
  bool get hasStructuredDetails =>
      (sabaqSurah?.trim().isNotEmpty ?? false) ||
      sabaqAyahFrom != null ||
      sabaqAyahTo != null ||
      sabqiPara != null ||
      manzilPara != null ||
      ghaltiCount != null ||
      (sabaqGrade?.trim().isNotEmpty ?? false) ||
      (sabqiGrade?.trim().isNotEmpty ?? false) ||
      (manzilGrade?.trim().isNotEmpty ?? false) ||
      targetPara != null ||
      targetDate != null ||
      recordType != 'daily' ||
      (nazraLevel?.trim().isNotEmpty ?? false) ||
      nazraPara != null ||
      nazraPage != null;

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
        sabaqSurah,
        sabaqAyahFrom,
        sabaqAyahTo,
        sabqiPara,
        manzilPara,
        ghaltiCount,
        sabaqGrade,
        sabqiGrade,
        manzilGrade,
        targetPara,
        targetDate,
        recordType,
        nazraLevel,
        nazraPara,
        nazraPage,
      ];
}

/// Thrown AFTER a Hifz record was saved successfully but its teacher
/// remarks could not be stored because the `teacher_remarks` column
/// does not exist yet (Phase 3 SQL not run). The record itself is
/// saved; only the remarks were dropped, and [message] says so. The
/// bloc turns this into a success message carrying the notice instead
/// of an error, so the teacher is not told the save failed.
/// Thrown AFTER a Hifz record was saved but its structured Phase 6c
/// fields could not be stored (supabase/phase6c_exams_hifz.sql not
/// run yet). Same contract as [HifzRemarksNotSavedException]: the
/// record saved; only the new details were dropped.
class HifzStructuredNotSavedException implements Exception {
  final String message;

  const HifzStructuredNotSavedException(this.message);

  @override
  String toString() => message;
}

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
