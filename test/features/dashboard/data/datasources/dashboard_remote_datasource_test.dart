import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_remote_datasource.dart';

void main() {
  late DashboardRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = DashboardRemoteDataSourceImpl();
  });

  test('should return executive dashboard stats from remote data source', () async {
    final result = await remoteDataSource.getDashboardStats();
    expect(result.totalStudents, equals(850));
    expect(result.totalStaff, equals(42));
    expect(result.studentAttendancePercentage, equals(94.5));
    expect(result.notices.length, equals(3));
  });
}
