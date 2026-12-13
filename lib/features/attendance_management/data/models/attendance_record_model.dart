import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

class AttendanceRecordModel extends AttendanceRecord {
  const AttendanceRecordModel({
    required super.id,
    required super.personId,
    required super.name,
    required super.rollOrEmployeeNumber,
    required super.type,
    required super.date,
    required super.status,
    required super.departmentOrGrade,
  });

  factory AttendanceRecordModel.fromJson(Map<String, dynamic> json) {
    DateTime parsedDate;
    try {
      final d = json['date'];
      if (d is String && d.isNotEmpty) {
        parsedDate = DateTime.parse(d);
      } else if (d is DateTime) {
        parsedDate = d;
      } else {
        parsedDate = DateTime.now();
      }
    } catch (_) {
      parsedDate = DateTime.now();
    }

    final rawStatus =
        (json['status'] as String? ?? 'present').toLowerCase().trim();
    final status = AttendanceStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == rawStatus,
      orElse: () => AttendanceStatus.present,
    );

    return AttendanceRecordModel(
      id: json['id']?.toString() ?? '',
      personId: json['person_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      rollOrEmployeeNumber: json['roll_or_employee_number']?.toString() ?? '',
      type: json['type']?.toString() ?? 'student',
      date: parsedDate,
      status: status,
      departmentOrGrade: json['department_or_grade']?.toString() ?? '',
    );
  }

  factory AttendanceRecordModel.fromEntity(AttendanceRecord entity) {
    return AttendanceRecordModel(
      id: entity.id,
      personId: entity.personId,
      name: entity.name,
      rollOrEmployeeNumber: entity.rollOrEmployeeNumber,
      type: entity.type,
      date: entity.date,
      status: entity.status,
      departmentOrGrade: entity.departmentOrGrade,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'person_id': personId,
      'name': name,
      'roll_or_employee_number': rollOrEmployeeNumber,
      'type': type,
      'date': date.toIso8601String(),
      'status': status.name,
      'department_or_grade': departmentOrGrade,
    };
  }

  Map<String, dynamic> toSupabaseJson() {
    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final map = <String, dynamic>{
      'person_id': personId,
      'name': name,
      'roll_or_employee_number': rollOrEmployeeNumber,
      'type': type,
      'date': dateStr,
      'status': status.name,
      'department_or_grade': departmentOrGrade,
    };
    final uuidRegex = RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
    if (uuidRegex.hasMatch(id)) {
      map['id'] = id;
    }
    return map;
  }
}
