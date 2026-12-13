import 'package:faiz_ul_kitab/features/system_release/data/datasources/release_local_datasource.dart';
import 'package:faiz_ul_kitab/features/system_release/domain/entities/system_release_status.dart';
import 'package:faiz_ul_kitab/features/system_release/domain/repositories/release_repository.dart';

class ReleaseRepositoryImpl implements ReleaseRepository {
  final ReleaseLocalDataSource localDataSource;

  ReleaseRepositoryImpl({required this.localDataSource});

  @override
  Future<SystemReleaseStatus> getReleaseStatus() async {
    return await localDataSource.getReleaseStatus();
  }

  @override
  Future<SystemReleaseStatus> runSystemDiagnostic() async {
    return await localDataSource.runSystemDiagnostic();
  }
}
