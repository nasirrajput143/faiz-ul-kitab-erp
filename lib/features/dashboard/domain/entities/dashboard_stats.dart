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
      ];
}
