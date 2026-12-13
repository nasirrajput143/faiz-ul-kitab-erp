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
    return HifzRecordModel(
      id: json['id'] as String? ?? '',
      studentId: json['student_id'] as String? ?? '',
      studentName: json['student_name'] as String? ?? '',
      rollNumber: json['roll_number'] as String? ?? '',
      currentPara: (json['current_para'] as num?)?.toInt() ?? 1,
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
      isCompletedHafiz: json['is_completed_hafiz'] as bool? ?? false,
      completionDate: json['completion_date'] != null
          ? DateTime.parse(json['completion_date'] as String)
          : null,
      totalParasCompleted: (json['total_paras_completed'] as num?)?.toInt() ?? 1,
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
}
