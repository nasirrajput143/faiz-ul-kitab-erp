import 'package:faiz_ul_kitab/features/dashboard/data/models/dashboard_stats_model.dart';

abstract class DashboardLocalDataSource {
  Future<DashboardStatsModel> getDashboardStats();
}

class DashboardLocalDataSourceImpl implements DashboardLocalDataSource {
  @override
  Future<DashboardStatsModel> getDashboardStats() async {
    // Simulate latency
    await Future.delayed(const Duration(milliseconds: 300));
    return const DashboardStatsModel(
      totalStudents: 850,
      totalStaff: 42,
      studentAttendancePercentage: 94.5,
      staffAttendancePercentage: 98.0,
      monthlyFeeCollected: 1250000.0,
      outstandingFees: 145000.0,
      hifzStudentsCount: 120,
      hifzCompletionsThisMonth: 14,
      recentActivities: [
        'New student admission: Muhammad Ahmed (Grade 5 / Hifz Dept)',
        'Monthly fee receipt generated for Roll #1042',
        'Staff attendance finalized by Principal Office',
        'Hifz Sabqi evaluation recorded for Halqa B',
        'Parent-teacher meeting scheduled for Friday',
      ],
      notices: [
        'Annual Mid-term Examinations start from 1st of next month.',
        'Hifz Department special Manzil revision test on Thursday.',
        'Staff meeting at 03:00 PM in Executive Conference Room.',
      ],
    );
  }
}
