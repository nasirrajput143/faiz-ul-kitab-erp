import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

abstract class AttendanceRepository {
  Future<List<AttendanceRecord>> getDailyRoster(
    DateTime date, {
    String? type,
    String? department,
  });

  Future<void> submitAttendance(List<AttendanceRecord> records);

  Future<List<AttendanceRecord>> getAttendanceHistory({
    String? personId,
    String? type,
    String? department,
    DateTime? startDate,
    DateTime? endDate,
  });

  Future<Map<String, dynamic>> getAttendanceStats({
    required DateTime date,
    String? department,
  });

  Future<Map<String, dynamic>> getMonthlyAttendanceStats({
    required int year,
    required int month,
    String? department,
  });
}
