import 'package:faiz_ul_kitab/features/dashboard/data/models/dashboard_stats_model.dart';

abstract class DashboardLocalDataSource {
  Future<DashboardStatsModel> getDashboardStats();
}

/// Honest zero stats: what an empty madrasa looks like.
const DashboardStatsModel zeroDashboardStats = DashboardStatsModel(
  totalStudents: 0,
  totalStaff: 0,
  studentAttendancePercentage: 0,
  staffAttendancePercentage: 0,
  monthlyFeeCollected: 0,
  outstandingFees: 0,
  hifzStudentsCount: 0,
  hifzCompletionsThisMonth: 0,
  recentActivities: [],
  notices: [],
);

/// In-memory dashboard store with NO seed/demo data.
///
/// Phase 2: the app aggregates dashboard stats from Supabase. This local
/// store only exists for tests and for repository constructions without a
/// remote datasource; it returns [zeroDashboardStats] so demo numbers can
/// never leak into the real app. Tests may pass [initialStats] to seed it
/// explicitly.
class DashboardLocalDataSourceImpl implements DashboardLocalDataSource {
  final DashboardStatsModel initialStats;

  DashboardLocalDataSourceImpl({this.initialStats = zeroDashboardStats});

  @override
  Future<DashboardStatsModel> getDashboardStats() async {
    return initialStats;
  }
}
