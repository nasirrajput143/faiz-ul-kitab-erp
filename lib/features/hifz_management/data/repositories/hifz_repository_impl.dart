import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_local_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/repositories/hifz_repository.dart';

class HifzRepositoryImpl implements HifzRepository {
  final HifzLocalDataSource localDataSource;
  final HifzRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  HifzRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  @override
  Future<List<HifzRecord>> getHifzRecords() async {
    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteRecords = await remoteDataSource!.getHifzRecords();
        return remoteRecords;
      } catch (_) {
        return await localDataSource.getHifzRecords();
      }
    }
    return await localDataSource.getHifzRecords();
  }

  @override
  Future<void> saveHifzRecord(HifzRecord record) async {
    final model = HifzRecordModel(
      id: record.id,
      studentId: record.studentId,
      studentName: record.studentName,
      rollNumber: record.rollNumber,
      currentPara: record.currentPara,
      sabaq: record.sabaq,
      sabqi: record.sabqi,
      manzil: record.manzil,
      grade: record.grade,
      recordDate: record.recordDate,
    );

    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        await remoteDataSource!.saveHifzRecord(model);
      } catch (_) {}
    }
    await localDataSource.saveHifzRecord(model);
  }
}
