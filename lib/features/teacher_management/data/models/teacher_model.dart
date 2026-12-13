import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';

class TeacherModel extends Teacher {
  const TeacherModel({
    required super.id,
    required super.name,
    required super.employeeId,
    required super.designation,
    required super.department,
    required super.phone,
    required super.qualification,
    required super.joiningDate,
    required super.status,
  });

  factory TeacherModel.fromJson(Map<dynamic, dynamic> rawJson) {
    final json = Map<String, dynamic>.from(rawJson);
    DateTime parsedDate;
    try {
      final jd = json['joining_date'];
      if (jd is String && jd.isNotEmpty) {
        parsedDate = DateTime.parse(jd);
      } else if (jd is DateTime) {
        parsedDate = jd;
      } else {
        parsedDate = DateTime.now();
      }
    } catch (_) {
      parsedDate = DateTime.now();
    }

    return TeacherModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      employeeId: json['employee_id']?.toString() ?? '',
      designation: json['designation']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      qualification: json['qualification']?.toString() ?? '',
      joiningDate: parsedDate,
      status: (json['status']?.toString().trim().isNotEmpty == true)
          ? json['status'].toString().trim()
          : 'Active',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'employee_id': employeeId,
      'designation': designation,
      'department': department,
      'phone': phone,
      'qualification': qualification,
      'joining_date': joiningDate.toIso8601String(),
      'status': status,
    };
  }

  Map<String, dynamic> toSupabaseJson() {
    final map = <String, dynamic>{
      'name': name,
      'employee_id': employeeId,
      'designation': designation,
      'department': department,
      'phone': phone,
      'qualification': qualification,
      'joining_date': joiningDate.toIso8601String(),
      'status': status,
    };
    final isUuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(id);
    if (isUuid) {
      map['id'] = id;
    }
    return map;
  }
}
