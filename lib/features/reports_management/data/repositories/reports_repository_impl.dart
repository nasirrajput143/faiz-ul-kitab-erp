import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/datasources/reports_local_datasource.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/datasources/reports_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/repositories/reports_repository.dart';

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
    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteReports = await remoteDataSource!.getAvailableReports();
        return remoteReports;
      } catch (_) {
        return await localDataSource.getAvailableReports();
      }
    }
    return await localDataSource.getAvailableReports();
  }

  @override
  Future<List<ReportItem>> filterReportsByCategory(
      ReportCategory? category) async {
    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteReports =
            await remoteDataSource!.filterReportsByCategory(category);
        return remoteReports;
      } catch (_) {
        return await localDataSource.filterReportsByCategory(category);
      }
    }
    return await localDataSource.filterReportsByCategory(category);
  }
}
