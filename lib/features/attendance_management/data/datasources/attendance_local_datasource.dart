import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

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

class AttendanceLocalDataSourceImpl implements AttendanceLocalDataSource {
  final List<AttendanceRecordModel> _roster = [
    AttendanceRecordModel(
      id: 'att_1',
      personId: 'std_rem_1',
      name: 'Muhammad Ali',
      rollOrEmployeeNumber: 'FK-2026-001',
      type: 'student',
      date: DateTime.now(),
      status: AttendanceStatus.present,
      departmentOrGrade: 'Hifz Department',
    ),
    AttendanceRecordModel(
      id: 'att_2',
      personId: 'std_rem_2',
      name: 'Usman Ghani',
      rollOrEmployeeNumber: 'FK-2026-002',
      type: 'student',
      date: DateTime.now(),
      status: AttendanceStatus.present,
      departmentOrGrade: 'Dars-e-Nizami',
    ),
    AttendanceRecordModel(
      id: 'att_3',
      personId: 'std_rem_3',
      name: 'Ayesha Siddiqa',
      rollOrEmployeeNumber: 'FK-2026-003',
      type: 'student',
      date: DateTime.now(),
      status: AttendanceStatus.absent,
      departmentOrGrade: 'Tajweed & Qiraat',
    ),
    AttendanceRecordModel(
      id: 'att_4',
      personId: 'tch_rem_1',
      name: 'Qari Abdul Majid',
      rollOrEmployeeNumber: 'TCH-01',
      type: 'staff',
      date: DateTime.now(),
      status: AttendanceStatus.present,
      departmentOrGrade: 'Hifz Department',
    ),
  ];

  @override
  Future<List<AttendanceRecordModel>> getDailyRoster(
    DateTime date, {
    String? type,
    String? department,
  }) async {
    await Future.delayed(const Duration(milliseconds: 50));
    var list = _roster.where((r) {
      final isSameDay = r.date.year == date.year &&
          r.date.month == date.month &&
          r.date.day == date.day;
      if (!isSameDay) return false;
      if (type != null && type.isNotEmpty && type != 'all') {
        if (r.type.toLowerCase() != type.toLowerCase()) return false;
      }
      if (department != null && department.isNotEmpty && department != 'ALL') {
        if (!r.departmentOrGrade.toLowerCase().contains(department.toLowerCase())) {
          return false;
        }
      }
      return true;
    }).toList();

    // If local has no records for this specific date, return roster mapped to this date
    if (list.isEmpty) {
      list = _roster.map((r) => AttendanceRecordModel(
        id: r.id,
        personId: r.personId,
        name: r.name,
        rollOrEmployeeNumber: r.rollOrEmployeeNumber,
        type: r.type,
        date: date,
        status: r.status,
        departmentOrGrade: r.departmentOrGrade,
      )).where((r) {
        if (type != null && type.isNotEmpty && type != 'all') {
          if (r.type.toLowerCase() != type.toLowerCase()) return false;
        }
        if (department != null && department.isNotEmpty && department != 'ALL') {
          if (!r.departmentOrGrade.toLowerCase().contains(department.toLowerCase())) {
            return false;
          }
        }
        return true;
      }).toList();
    }

    return list;
  }

  @override
  Future<void> submitAttendance(List<AttendanceRecordModel> records) async {
    await Future.delayed(const Duration(milliseconds: 50));
    for (var record in records) {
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
    await Future.delayed(const Duration(milliseconds: 50));
    return _roster.where((r) {
      if (personId != null && personId.isNotEmpty && r.personId != personId) return false;
      if (type != null && type.isNotEmpty && type != 'all' && r.type.toLowerCase() != type.toLowerCase()) {
        return false;
      }
      if (department != null && department.isNotEmpty && department != 'ALL') {
        if (!r.departmentOrGrade.toLowerCase().contains(department.toLowerCase())) return false;
      }
      if (startDate != null && r.date.isBefore(startDate)) return false;
      if (endDate != null && r.date.isAfter(endDate)) return false;
      return true;
    }).toList();
  }
}
