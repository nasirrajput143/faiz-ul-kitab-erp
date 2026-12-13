import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/datasources/reports_local_datasource.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/datasources/reports_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/repositories/reports_repository.dart';

/// Phase 2: when a remote datasource is present it is the only source of
/// truth and its errors propagate to the UI. The local store is used only
/// when no remote datasource was provided (tests). Previously every
/// remote failure silently fell back to demo reports.
class ReportsRepositoryImpl implements ReportsRepository {
  final ReportsLocalDataSource localDataSource;
  final ReportsRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  ReportsRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  @override
  Future<List<ReportItem>> getAvailableReports() async {
    if (remoteDataSource != null) {
      return remoteDataSource!.getAvailableReports();
    }
    return localDataSource.getAvailableReports();
  }

  @override
  Future<List<ReportItem>> filterReportsByCategory(
      ReportCategory? category) async {
    if (remoteDataSource != null) {
      return remoteDataSource!.filterReportsByCategory(category);
    }
    return localDataSource.filterReportsByCategory(category);
  }
}
