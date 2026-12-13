import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/repositories/attendance_repository.dart';

class AttendanceRepositoryImpl implements AttendanceRepository {
  final AttendanceLocalDataSource localDataSource;
  final AttendanceRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  AttendanceRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  @override
  Future<List<AttendanceRecord>> getDailyRoster(
    DateTime date, {
    String? type,
    String? department,
  }) async {
    if (remoteDataSource != null) {
      try {
        final remoteRoster = await remoteDataSource!.getDailyRoster(
          date,
          type: type,
          department: department,
        );
        return remoteRoster;
      } catch (e) {
        // Fall back to local data source if remote query fails (e.g. offline/mock testing)
        return await localDataSource.getDailyRoster(
          date,
          type: type,
          department: department,
        );
      }
    }
    return await localDataSource.getDailyRoster(
      date,
      type: type,
      department: department,
    );
  }

  @override
  Future<void> submitAttendance(List<AttendanceRecord> records) async {
    final models = records.map((r) => AttendanceRecordModel.fromEntity(r)).toList();

    if (remoteDataSource != null) {
      // Must not silently swallow errors. If Supabase fails, propagate to show error state.
      await remoteDataSource!.submitAttendance(models);
      try {
        await localDataSource.submitAttendance(models);
      } catch (_) {}
      return;
    }

    await localDataSource.submitAttendance(models);
  }

  @override
  Future<List<AttendanceRecord>> getAttendanceHistory({
    String? personId,
    String? type,
    String? department,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (remoteDataSource != null) {
      try {
        return await remoteDataSource!.getAttendanceHistory(
          personId: personId,
          type: type,
          department: department,
          startDate: startDate,
          endDate: endDate,
        );
      } catch (_) {
        return await localDataSource.getAttendanceHistory(
          personId: personId,
          type: type,
          department: department,
          startDate: startDate,
          endDate: endDate,
        );
      }
    }
    return await localDataSource.getAttendanceHistory(
      personId: personId,
      type: type,
      department: department,
      startDate: startDate,
      endDate: endDate,
    );
  }

  @override
  Future<Map<String, dynamic>> getAttendanceStats({
    required DateTime date,
    String? department,
  }) async {
    final roster = await getDailyRoster(date, department: department);
    int present = 0;
    int absent = 0;
    int lateCount = 0;
    int leave = 0;

    for (final r in roster) {
      switch (r.status) {
        case AttendanceStatus.present:
          present++;
          break;
        case AttendanceStatus.absent:
          absent++;
          break;
        case AttendanceStatus.late:
          lateCount++;
          break;
        case AttendanceStatus.leave:
          leave++;
          break;
      }
    }

    final total = roster.length;
    final rate = total > 0 ? ((present + lateCount) / total * 100) : 0.0;

    return {
      'total': total,
      'present': present,
      'absent': absent,
      'late': lateCount,
      'leave': leave,
      'attendanceRate': rate,
    };
  }

  @override
  Future<Map<String, dynamic>> getMonthlyAttendanceStats({
    required int year,
    required int month,
    String? department,
  }) async {
    final startDate = DateTime(year, month, 1);
    final endDate = DateTime(year, month + 1, 0, 23, 59, 59);

    final history = await getAttendanceHistory(
      department: department,
      startDate: startDate,
      endDate: endDate,
    );

    int present = 0;
    int absent = 0;
    int lateCount = 0;
    int leave = 0;

    for (final r in history) {
      switch (r.status) {
        case AttendanceStatus.present:
          present++;
          break;
        case AttendanceStatus.absent:
          absent++;
          break;
        case AttendanceStatus.late:
          lateCount++;
          break;
        case AttendanceStatus.leave:
          leave++;
          break;
      }
    }

    final total = history.length;
    final rate = total > 0 ? ((present + lateCount) / total * 100) : 0.0;

    return {
      'totalDaysTracked': total,
      'presentDays': present,
      'absentDays': absent,
      'lateDays': lateCount,
      'leaveDays': leave,
      'overallRate': rate,
    };
  }
}
