import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_remote_datasource.dart';

/// Phase 2: the remote datasource aggregates real Supabase tables and no
/// longer serves hardcoded demo stats. Without an initialized Supabase
/// client it must fail loudly instead of silently returning fake data.
/// The aggregation math is covered by dashboard_aggregation_test.dart.
void main() {
  late DashboardRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = DashboardRemoteDataSourceImpl();
  });

  test(
      'getDashboardStats throws when Supabase is not initialized (no demo fallback)',
      () async {
    expect(
      () => remoteDataSource.getDashboardStats(),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });

  test('local store returns honest zero stats by default', () async {
    final stats = await DashboardLocalDataSourceImpl().getDashboardStats();
    expect(stats.totalStudents, equals(0));
    expect(stats.totalStaff, equals(0));
    expect(stats.studentAttendancePercentage, equals(0));
    expect(stats.monthlyFeeCollected, equals(0));
    expect(stats.recentActivities, isEmpty);
    expect(stats.notices, isEmpty);
  });
}
