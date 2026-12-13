import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';

class ExamResultModel {
  final String id;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final String examTitle;
  final String department;
  final String subject;
  final double totalMarks;
  final double obtainedMarks;
  final double percentage;
  final String grade;
  final String teacherRemarks;
  final DateTime examDate;

  /// Phase 6c: absent in this subject (new exam_marks rows mapped to
  /// this shape for report cards). Legacy exam_results rows have no
  /// absent flag and read as false.
  final bool isAbsent;

  const ExamResultModel({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    required this.examTitle,
    required this.department,
    required this.subject,
    required this.totalMarks,
    required this.obtainedMarks,
    required this.percentage,
    required this.grade,
    required this.teacherRemarks,
    required this.examDate,
    this.isAbsent = false,
  });

  factory ExamResultModel.fromJson(Map<String, dynamic> json) {
    final total = (json['total_marks'] as num?)?.toDouble() ?? 100.0;
    final obtained = (json['obtained_marks'] as num?)?.toDouble() ?? 0.0;
    final calculatedPercent = total > 0 ? (obtained / total) * 100 : 0.0;

    return ExamResultModel(
      id: json['id']?.toString() ?? '',
      studentId: json['student_id']?.toString() ?? '',
      studentName: json['student_name']?.toString() ?? '',
      rollNumber: json['roll_number']?.toString() ?? '',
      examTitle: json['exam_title']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      subject: json['subject']?.toString() ?? '',
      totalMarks: total,
      obtainedMarks: obtained,
      percentage: (json['percentage'] as num?)?.toDouble() ?? calculatedPercent,
      grade: gradeForPercentage(calculatedPercent),
      teacherRemarks: json['teacher_remarks']?.toString() ?? '',
      examDate: json['exam_date'] != null
          ? DateTime.tryParse(json['exam_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isAbsent: json['is_absent'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_id': studentId,
      'student_name': studentName,
      'roll_number': rollNumber,
      'exam_title': examTitle,
      'department': department,
      'subject': subject,
      'total_marks': totalMarks,
      'obtained_marks': obtainedMarks,
      'percentage': percentage,
      'grade': grade,
      'teacher_remarks': teacherRemarks,
      'exam_date': examDate.toIso8601String().split('T').first,
    };
  }

  /// The one grading scale (Phase 6c). Kept as a named entry point so
  /// legacy callers/tests share exactly the app-wide computation.
  static String calculateGrade(double percentage,
          [GradingScale? scale]) =>
      gradeForPercentage(percentage, scale);

  /// Payload for inserting into Supabase. The UI generates text ids like
  /// 'res-<timestamp>'; those are omitted so Postgres generates a uuid.
  /// student_id is only sent when it is a real students.id uuid.
  Map<String, dynamic> toSupabaseJson() {
    final map = toJson();
    if (!isUuidValue(id)) map.remove('id');
    if (!isUuidValue(studentId)) map.remove('student_id');
    return map;
  }
}
