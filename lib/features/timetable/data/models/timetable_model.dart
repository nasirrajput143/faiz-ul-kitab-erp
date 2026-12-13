import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';

class TimetableModel {
  final String id;
  final String department;
  final String dayOfWeek;
  final String periodName;
  final String startTime;
  final String endTime;
  final String subject;
  final String teacherName;
  final String roomNumber;

  const TimetableModel({
    required this.id,
    required this.department,
    required this.dayOfWeek,
    required this.periodName,
    required this.startTime,
    required this.endTime,
    required this.subject,
    required this.teacherName,
    required this.roomNumber,
  });

  factory TimetableModel.fromJson(Map<String, dynamic> json) {
    return TimetableModel(
      id: json['id']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      dayOfWeek: json['day_of_week']?.toString() ?? 'Monday',
      periodName: json['period_name']?.toString() ?? '',
      startTime: json['start_time']?.toString() ?? '08:00 AM',
      endTime: json['end_time']?.toString() ?? '09:00 AM',
      subject: json['subject']?.toString() ?? '',
      teacherName: json['teacher_name']?.toString() ?? '',
      roomNumber: json['room_number']?.toString() ?? 'Hall 1',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'department': department,
      'day_of_week': dayOfWeek,
      'period_name': periodName,
      'start_time': startTime,
      'end_time': endTime,
      'subject': subject,
      'teacher_name': teacherName,
      'room_number': roomNumber,
    };
  }

  /// Payload for inserting into Supabase. The UI generates text ids like
  /// 'tt-<timestamp>'; those are omitted so Postgres generates a uuid.
  Map<String, dynamic> toSupabaseJson() {
    final map = toJson();
    if (!isUuidValue(id)) map.remove('id');
    return map;
  }
}
