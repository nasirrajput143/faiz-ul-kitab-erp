import 'package:faiz_ul_kitab/features/structure_management/domain/entities/structure.dart';

/// Row parsing + insert/update payload builders for the Phase 6a
/// structure tables. Parsers are tolerant (missing keys, numbers sent
/// as strings) because rows may come from a database where the SQL was
/// only partially applied; payload builders are pure so they can be
/// unit-tested without a backend.

String? _nullableString(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

int? _nullableInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString().trim() ?? '');
}

DateTime? _nullableDate(Object? value) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) return null;
  return DateTime.tryParse(text);
}

String _dateOnly(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

AcademicYear academicYearFromJson(Map<String, dynamic> json) {
  return AcademicYear(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    startDate: _nullableDate(json['start_date']),
    endDate: _nullableDate(json['end_date']),
    isCurrent: json['is_current'] == true,
  );
}

Map<String, dynamic> academicYearPayload({
  required String name,
  DateTime? startDate,
  DateTime? endDate,
}) {
  return {
    'name': name.trim(),
    'start_date': startDate == null ? null : _dateOnly(startDate),
    'end_date': endDate == null ? null : _dateOnly(endDate),
  };
}

SchoolClass schoolClassFromJson(Map<String, dynamic> json) {
  return SchoolClass(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    levelOrder: _nullableInt(json['level_order']) ?? 0,
    academicYearId: _nullableString(json['academic_year_id']),
  );
}

Map<String, dynamic> schoolClassPayload({
  required String name,
  required int levelOrder,
  String? academicYearId,
}) {
  return {
    'name': name.trim(),
    'level_order': levelOrder,
    'academic_year_id': _nullableString(academicYearId),
  };
}

ClassSection classSectionFromJson(Map<String, dynamic> json) {
  return ClassSection(
    id: json['id']?.toString() ?? '',
    classId: json['class_id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    classTeacherId: _nullableString(json['class_teacher_id']),
    capacity: _nullableInt(json['capacity']),
  );
}

Map<String, dynamic> classSectionPayload({
  required String classId,
  required String name,
  String? classTeacherId,
  int? capacity,
}) {
  return {
    'class_id': classId.trim(),
    'name': name.trim(),
    'class_teacher_id': _nullableString(classTeacherId),
    'capacity': capacity,
  };
}

Subject subjectFromJson(Map<String, dynamic> json) {
  return Subject(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    code: _nullableString(json['code']),
  );
}

Map<String, dynamic> subjectPayload({
  required String name,
  String? code,
}) {
  return {
    'name': name.trim(),
    'code': _nullableString(code),
  };
}

SubjectAssignment subjectAssignmentFromJson(Map<String, dynamic> json) {
  return SubjectAssignment(
    id: json['id']?.toString() ?? '',
    classId: json['class_id']?.toString() ?? '',
    sectionId: _nullableString(json['section_id']),
    subjectId: json['subject_id']?.toString() ?? '',
    teacherId: json['teacher_id']?.toString() ?? '',
  );
}

Map<String, dynamic> subjectAssignmentPayload({
  required String classId,
  String? sectionId,
  required String subjectId,
  required String teacherId,
}) {
  return {
    'class_id': classId.trim(),
    'section_id': _nullableString(sectionId),
    'subject_id': subjectId.trim(),
    'teacher_id': teacherId.trim(),
  };
}
