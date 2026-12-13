import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/dashboard/domain/entities/dashboard_stats.dart';
import 'package:faiz_ul_kitab/features/dashboard/domain/repositories/dashboard_repository.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  final DashboardLocalDataSource localDataSource;
  final DashboardRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  DashboardRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  @override
  Future<DashboardStats> getDashboardStats() async {
    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteStats = await remoteDataSource!.getDashboardStats();
        return remoteStats;
      } catch (_) {
        return await localDataSource.getDashboardStats();
      }
    }
    return await localDataSource.getDashboardStats();
  }
}
