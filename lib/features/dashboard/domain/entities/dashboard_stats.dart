import 'package:equatable/equatable.dart';

class DashboardStats extends Equatable {
  final int totalStudents;
  final int totalStaff;
  final double studentAttendancePercentage;
  final double staffAttendancePercentage;
  final double monthlyFeeCollected;
  final double outstandingFees;
  final int hifzStudentsCount;
  final int hifzCompletionsThisMonth;
  final List<String> recentActivities;
  final List<String> notices;

  /// Leave applications awaiting an admin/principal decision
  /// (best-effort; 0 when the Phase 7 table is unavailable).
  final int pendingLeaveCount;

  const DashboardStats({
    required this.totalStudents,
    required this.totalStaff,
    required this.studentAttendancePercentage,
    required this.staffAttendancePercentage,
    required this.monthlyFeeCollected,
    required this.outstandingFees,
    required this.hifzStudentsCount,
    required this.hifzCompletionsThisMonth,
    required this.recentActivities,
    required this.notices,
    this.pendingLeaveCount = 0,
  });

  @override
  List<Object?> get props => [
        totalStudents,
        totalStaff,
        studentAttendancePercentage,
        staffAttendancePercentage,
        monthlyFeeCollected,
        outstandingFees,
        hifzStudentsCount,
        hifzCompletionsThisMonth,
        recentActivities,
        notices,
        pendingLeaveCount,
      ];
}
