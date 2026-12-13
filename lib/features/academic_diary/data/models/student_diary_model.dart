import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';

class StudentDiaryModel {
  final String id;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final String department;
  final String subject;
  final String teacherName;
  final DateTime date;
  final String classwork;
  final String homework;
  final String? teacherRemarks;
  final String? instructions;
  final bool isCompleted;

  const StudentDiaryModel({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    required this.department,
    required this.subject,
    required this.teacherName,
    required this.date,
    required this.classwork,
    required this.homework,
    this.teacherRemarks,
    this.instructions,
    this.isCompleted = false,
  });

  factory StudentDiaryModel.fromJson(Map<String, dynamic> json) {
    return StudentDiaryModel(
      id: json['id']?.toString() ?? '',
      studentId: json['student_id']?.toString() ?? '',
      studentName: json['student_name']?.toString() ?? '',
      rollNumber: json['roll_number']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      subject: json['subject']?.toString() ?? '',
      teacherName: json['teacher_name']?.toString() ?? '',
      date: json['date'] != null
          ? DateTime.tryParse(json['date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      classwork: json['classwork']?.toString() ?? '',
      homework: json['homework']?.toString() ?? '',
      teacherRemarks: json['teacher_remarks']?.toString(),
      instructions: json['instructions']?.toString(),
      isCompleted: json['is_completed'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_id': studentId,
      'student_name': studentName,
      'roll_number': rollNumber,
      'department': department,
      'subject': subject,
      'teacher_name': teacherName,
      'date':
          "${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}",
      'classwork': classwork,
      'homework': homework,
      if (teacherRemarks != null) 'teacher_remarks': teacherRemarks,
      if (instructions != null) 'instructions': instructions,
      'is_completed': isCompleted,
    };
  }

  /// Payload for inserting into Supabase. The UI generates text ids like
  /// 'dir-<timestamp>'; those are omitted so Postgres generates a uuid.
  /// student_id is only sent when it is a real students.id uuid.
  Map<String, dynamic> toSupabaseJson() {
    final map = toJson();
    if (!isUuidValue(id)) map.remove('id');
    if (!isUuidValue(studentId)) map.remove('student_id');
    return map;
  }
}
