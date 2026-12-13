import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';

abstract class AttendanceLocalDataSource {
  Future<List<AttendanceRecordModel>> getDailyRoster(
    DateTime date, {
    String? type,
    String? department,
  });

  Future<void> submitAttendance(List<AttendanceRecordModel> records);

  Future<List<AttendanceRecordModel>> getAttendanceHistory({
    String? personId,
    String? type,
    String? department,
    DateTime? startDate,
    DateTime? endDate,
  });
}

/// In-memory attendance store with NO seed/demo data. See
/// StudentLocalDataSourceImpl for the Phase 1 rationale.
class AttendanceLocalDataSourceImpl implements AttendanceLocalDataSource {
  final List<AttendanceRecordModel> _roster;

  AttendanceLocalDataSourceImpl(
      {List<AttendanceRecordModel> initialRecords = const []})
      : _roster = List.of(initialRecords);

  bool _matches(AttendanceRecordModel r, String? type, String? department) {
    if (type != null && type.isNotEmpty && type != 'all') {
      if (r.type.toLowerCase() != type.toLowerCase()) return false;
    }
    if (department != null && department.isNotEmpty && department != 'ALL') {
      if (!r.departmentOrGrade
          .toLowerCase()
          .contains(department.toLowerCase())) {
        return false;
      }
    }
    return true;
  }

  @override
  Future<List<AttendanceRecordModel>> getDailyRoster(
    DateTime date, {
    String? type,
    String? department,
  }) async {
    return _roster.where((r) {
      final isSameDay = r.date.year == date.year &&
          r.date.month == date.month &&
          r.date.day == date.day;
      return isSameDay && _matches(r, type, department);
    }).toList();
  }

  @override
  Future<void> submitAttendance(List<AttendanceRecordModel> records) async {
    for (final record in records) {
      final index = _roster.indexWhere((r) =>
          (r.id.isNotEmpty && r.id == record.id) ||
          (r.personId == record.personId &&
              r.date.year == record.date.year &&
              r.date.month == record.date.month &&
              r.date.day == record.date.day));
      if (index != -1) {
        _roster[index] = record;
      } else {
        _roster.add(record);
      }
    }
  }

  @override
  Future<List<AttendanceRecordModel>> getAttendanceHistory({
    String? personId,
    String? type,
    String? department,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    return _roster.where((r) {
      if (personId != null && personId.isNotEmpty && r.personId != personId) {
        return false;
      }
      if (!_matches(r, type, department)) return false;
      if (startDate != null && r.date.isBefore(startDate)) return false;
      if (endDate != null && r.date.isAfter(endDate)) return false;
      return true;
    }).toList();
  }
}
