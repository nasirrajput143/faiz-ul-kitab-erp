import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/datasources/reports_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

void main() {
  late ReportsRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = ReportsRemoteDataSourceImpl();
  });

  test('should return default analytical reports from remote data source', () async {
    final result = await remoteDataSource.getAvailableReports();
    expect(result.length, equals(3));
    expect(result.first.title, contains('Financial Audit'));
  });

  test('should filter remote reports by category', () async {
    final result = await remoteDataSource.filterReportsByCategory(ReportCategory.attendance);
    expect(result.length, equals(1));
    expect(result.first.category, equals(ReportCategory.attendance));
  });
}
