import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

class HifzRecordModel extends HifzRecord {
  const HifzRecordModel({
    required super.id,
    required super.studentId,
    required super.studentName,
    required super.rollNumber,
    required super.currentPara,
    required super.sabaq,
    required super.sabqi,
    required super.manzil,
    required super.grade,
    required super.recordDate,
    super.teacherRemarks,
    super.isCompletedHafiz,
    super.completionDate,
    super.totalParasCompleted,
  });

  factory HifzRecordModel.fromJson(Map<String, dynamic> json) {
    final currentPara = (json['current_para'] as num?)?.toInt() ?? 1;
    return HifzRecordModel(
      id: json['id'] as String? ?? '',
      studentId: json['student_id'] as String? ?? '',
      studentName: json['student_name'] as String? ?? '',
      rollNumber: json['roll_number'] as String? ?? '',
      currentPara: currentPara,
      sabaq: json['sabaq'] as String? ?? '',
      sabqi: json['sabqi'] as String? ?? '',
      manzil: json['manzil'] as String? ?? '',
      grade: HifzGrade.values.firstWhere(
        (e) => e.name == json['grade'],
        orElse: () => HifzGrade.mumtaz,
      ),
      recordDate: json['record_date'] != null
          ? DateTime.parse(json['record_date'] as String)
          : DateTime.now(),
      teacherRemarks: json['teacher_remarks'] as String? ?? '',
      // The live `hifz_records` table has no is_completed_hafiz /
      // total_paras_completed columns, so derive them from current_para
      // when they are absent.
      isCompletedHafiz:
          json['is_completed_hafiz'] as bool? ?? currentPara >= 30,
      completionDate: json['completion_date'] != null
          ? DateTime.parse(json['completion_date'] as String)
          : null,
      totalParasCompleted:
          (json['total_paras_completed'] as num?)?.toInt() ?? currentPara,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_id': studentId,
      'student_name': studentName,
      'roll_number': rollNumber,
      'current_para': currentPara,
      'sabaq': sabaq,
      'sabqi': sabqi,
      'manzil': manzil,
      'grade': grade.name,
      'record_date': recordDate.toIso8601String(),
      'teacher_remarks': teacherRemarks,
      'is_completed_hafiz': isCompletedHafiz,
      'completion_date': completionDate?.toIso8601String(),
      'total_paras_completed': totalParasCompleted,
    };
  }

  /// Payload for the Supabase `hifz_records` table.
  ///
  /// `id` and `student_id` are uuid columns, so UI-generated placeholder
  /// values are omitted. Phase 3 adds the `teacher_remarks` column
  /// (supabase/phase3_parent_links.sql), so remarks are now sent; the
  /// datasource retries without them if the column is missing. The
  /// table still has no is_completed_hafiz / completion_date /
  /// total_paras_completed columns, so those fields are never sent.
  /// `record_date` is a `date` column, sent as `yyyy-MM-dd` only.
  Map<String, dynamic> toSupabaseJson() {
    final map = <String, dynamic>{
      'student_name': studentName,
      'roll_number': rollNumber,
      'current_para': currentPara,
      'sabaq': sabaq,
      'sabqi': sabqi,
      'manzil': manzil,
      'grade': grade.name,
      'record_date': _dateOnly(recordDate),
      'teacher_remarks': teacherRemarks,
    };
    if (isUuidValue(id)) {
      map['id'] = id;
    }
    if (isUuidValue(studentId)) {
      map['student_id'] = studentId;
    }
    return map;
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
