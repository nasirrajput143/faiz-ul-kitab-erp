import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';

/// Phase 6a columns on public.teachers. A save payload always carries
/// them (nulls included, so clearing a field works once the SQL has
/// run); before supabase/phase6a_structure.sql runs, the datasource
/// retries once with these keys stripped — see
/// TeacherRemoteDataSourceImpl.
const List<String> teacherPhase6Columns = [
  'cnic',
  'salary_basic',
  'bank_name',
  'bank_account',
  'address',
  'photo_path',
];

String? _nullableString(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

double? _nullableDouble(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString().trim() ?? '');
}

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
    super.cnic,
    super.salaryBasic,
    super.bankName,
    super.bankAccount,
    super.address,
    super.photoPath,
  });

  factory TeacherModel.fromTeacher(Teacher teacher) {
    return TeacherModel(
      id: teacher.id,
      name: teacher.name,
      employeeId: teacher.employeeId,
      designation: teacher.designation,
      department: teacher.department,
      phone: teacher.phone,
      qualification: teacher.qualification,
      joiningDate: teacher.joiningDate,
      status: teacher.status,
      cnic: teacher.cnic,
      salaryBasic: teacher.salaryBasic,
      bankName: teacher.bankName,
      bankAccount: teacher.bankAccount,
      address: teacher.address,
      photoPath: teacher.photoPath,
    );
  }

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
      // Phase 6a fields: absent (pre-SQL rows) parse as null.
      cnic: _nullableString(json['cnic']),
      salaryBasic: _nullableDouble(json['salary_basic']),
      bankName: _nullableString(json['bank_name']),
      bankAccount: _nullableString(json['bank_account']),
      address: _nullableString(json['address']),
      photoPath: _nullableString(json['photo_path']),
    );
  }

  /// The Phase 6a part of the save payload (keys always present so
  /// fields can be cleared; blank strings become null).
  Map<String, dynamic> phase6Json() {
    return {
      'cnic': _nullableString(cnic),
      'salary_basic': salaryBasic,
      'bank_name': _nullableString(bankName),
      'bank_account': _nullableString(bankAccount),
      'address': _nullableString(address),
      'photo_path': _nullableString(photoPath),
    };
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
      ...phase6Json(),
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
      ...phase6Json(),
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
