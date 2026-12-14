import 'package:faiz_ul_kitab/features/dashboard/domain/entities/dashboard_stats.dart';

class DashboardStatsModel extends DashboardStats {
  const DashboardStatsModel({
    required super.totalStudents,
    required super.totalStaff,
    required super.studentAttendancePercentage,
    required super.staffAttendancePercentage,
    required super.monthlyFeeCollected,
    required super.outstandingFees,
    required super.hifzStudentsCount,
    required super.hifzCompletionsThisMonth,
    required super.recentActivities,
    required super.notices,
    super.pendingLeaveCount,
  });

  factory DashboardStatsModel.fromJson(Map<String, dynamic> json) {
    return DashboardStatsModel(
      totalStudents: json['total_students'] as int? ?? 0,
      totalStaff: json['total_staff'] as int? ?? 0,
      studentAttendancePercentage:
          (json['student_attendance_percentage'] as num?)?.toDouble() ?? 0.0,
      staffAttendancePercentage:
          (json['staff_attendance_percentage'] as num?)?.toDouble() ?? 0.0,
      monthlyFeeCollected:
          (json['monthly_fee_collected'] as num?)?.toDouble() ?? 0.0,
      outstandingFees: (json['outstanding_fees'] as num?)?.toDouble() ?? 0.0,
      hifzStudentsCount: json['hifz_students_count'] as int? ?? 0,
      hifzCompletionsThisMonth:
          json['hifz_completions_this_month'] as int? ?? 0,
      recentActivities: (json['recent_activities'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      pendingLeaveCount: json['pending_leave_count'] as int? ?? 0,
      notices: (json['notices'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'total_students': totalStudents,
      'total_staff': totalStaff,
      'student_attendance_percentage': studentAttendancePercentage,
      'staff_attendance_percentage': staffAttendancePercentage,
      'monthly_fee_collected': monthlyFeeCollected,
      'outstanding_fees': outstandingFees,
      'hifz_students_count': hifzStudentsCount,
      'hifz_completions_this_month': hifzCompletionsThisMonth,
      'recent_activities': recentActivities,
      'notices': notices,
      'pending_leave_count': pendingLeaveCount,
    };
  }
}
