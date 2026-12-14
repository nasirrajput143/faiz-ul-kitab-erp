import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';

/// One row of `public.leave_applications`
/// (supabase/phase7_parts/a_calendar_leave.sql, shipped to the user as
/// part of supabase/phase7_operations.sql).
///
/// Exactly one of [studentId] / [teacherId] is set, matching
/// [personType] ('student' | 'teacher'). [applicantUserId] is the login
/// that submitted it (the person themself, a linked parent, or an
/// admin/principal applying on someone's behalf). [status] is
/// 'pending' | 'approved' | 'rejected'; [leaveType] is
/// 'sick' | 'casual' | 'urgent' | 'other'.
///
/// [personName] is resolved by the datasource for display only — it is
/// not a column and is never sent back to Supabase.
class LeaveApplicationModel {
  final String id;
  final String personType;
  final String? studentId;
  final String? teacherId;
  final String? applicantUserId;
  final String leaveType;
  final DateTime startDate;
  final DateTime endDate;
  final String reason;
  final String status;
  final String? approverNote;
  final String? decidedBy;
  final DateTime? decidedAt;
  final DateTime? createdAt;
  final String? personName;

  const LeaveApplicationModel({
    required this.id,
    required this.personType,
    this.studentId,
    this.teacherId,
    this.applicantUserId,
    required this.leaveType,
    required this.startDate,
    required this.endDate,
    this.reason = '',
    this.status = 'pending',
    this.approverNote,
    this.decidedBy,
    this.decidedAt,
    this.createdAt,
    this.personName,
  });

  static const List<String> personTypes = ['student', 'teacher'];
  static const List<String> leaveTypes = ['sick', 'casual', 'urgent', 'other'];
  static const List<String> statuses = ['pending', 'approved', 'rejected'];

  /// The students.id / teachers.id this application is about.
  String? get personId => personType == 'teacher' ? teacherId : studentId;

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isApproved => status.toLowerCase() == 'approved';
  bool get isRejected => status.toLowerCase() == 'rejected';

  LeaveApplicationModel copyWith({
    String? id,
    String? personType,
    String? studentId,
    String? teacherId,
    String? applicantUserId,
    String? leaveType,
    DateTime? startDate,
    DateTime? endDate,
    String? reason,
    String? status,
    String? approverNote,
    String? decidedBy,
    DateTime? decidedAt,
    DateTime? createdAt,
    String? personName,
  }) {
    return LeaveApplicationModel(
      id: id ?? this.id,
      personType: personType ?? this.personType,
      studentId: studentId ?? this.studentId,
      teacherId: teacherId ?? this.teacherId,
      applicantUserId: applicantUserId ?? this.applicantUserId,
      leaveType: leaveType ?? this.leaveType,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      reason: reason ?? this.reason,
      status: status ?? this.status,
      approverNote: approverNote ?? this.approverNote,
      decidedBy: decidedBy ?? this.decidedBy,
      decidedAt: decidedAt ?? this.decidedAt,
      createdAt: createdAt ?? this.createdAt,
      personName: personName ?? this.personName,
    );
  }

  factory LeaveApplicationModel.fromJson(Map<String, dynamic> json) {
    final start = _parseDate(json['start_date']) ?? DateTime.now();
    final end = _parseDate(json['end_date']) ?? start;
    return LeaveApplicationModel(
      id: json['id']?.toString() ?? '',
      personType: (json['person_type']?.toString() ?? 'student').toLowerCase(),
      studentId: json['student_id']?.toString(),
      teacherId: json['teacher_id']?.toString(),
      applicantUserId: json['applicant_user_id']?.toString(),
      leaveType: (json['leave_type']?.toString() ?? 'other').toLowerCase(),
      startDate: start,
      endDate: end.isBefore(start) ? start : end,
      reason: json['reason']?.toString() ?? '',
      status: (json['status']?.toString() ?? 'pending').toLowerCase(),
      approverNote: json['approver_note']?.toString(),
      decidedBy: json['decided_by']?.toString(),
      decidedAt: json['decided_at'] != null
          ? DateTime.tryParse(json['decided_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      personName: json['person_name']?.toString(),
    );
  }

  static DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'person_type': personType.toLowerCase(),
      'student_id': studentId,
      'teacher_id': teacherId,
      'applicant_user_id': applicantUserId,
      'leave_type': leaveType.toLowerCase(),
      'start_date': CalendarEventModel.formatDate(startDate),
      'end_date': CalendarEventModel.formatDate(endDate),
      'reason': reason,
      'status': status.toLowerCase(),
      if (approverNote != null) 'approver_note': approverNote,
      if (decidedBy != null) 'decided_by': decidedBy,
      if (decidedAt != null) 'decided_at': decidedAt!.toIso8601String(),
    };
  }

  /// Payload for inserting into Supabase. Non-uuid UI ids are omitted
  /// so Postgres generates the uuid; a non-uuid applicant id is dropped
  /// rather than failing the uuid column.
  Map<String, dynamic> toSupabaseJson() {
    final map = toJson();
    if (!isUuidValue(id)) map.remove('id');
    final applicant = applicantUserId;
    if (applicant != null && !isUuidValue(applicant)) {
      map.remove('applicant_user_id');
    }
    final decider = decidedBy;
    if (decider != null && !isUuidValue(decider)) map.remove('decided_by');
    return map;
  }
}
