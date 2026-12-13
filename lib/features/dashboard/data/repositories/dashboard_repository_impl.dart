import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/dashboard/domain/entities/dashboard_stats.dart';
import 'package:faiz_ul_kitab/features/dashboard/domain/repositories/dashboard_repository.dart';

/// Phase 2: when a remote datasource is present it is the only source of
/// truth and its errors propagate to the UI. The local store is used only
/// when no remote datasource was provided (tests). Previously every
/// remote failure silently fell back to demo stats.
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
    if (remoteDataSource != null) {
      return remoteDataSource!.getDashboardStats();
    }
    return localDataSource.getDashboardStats();
  }
}
