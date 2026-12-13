import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_local_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/repositories/hifz_repository.dart';

/// Phase 2: when a remote datasource is present it is the only source of
/// truth and its errors propagate to the UI. The local store is used only
/// when no remote datasource was provided (tests). Previously every remote
/// failure silently fell back to demo Hifz records.
class HifzRepositoryImpl implements HifzRepository {
  final HifzLocalDataSource localDataSource;
  final HifzRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  HifzRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  HifzRecordModel _toModel(HifzRecord record) => HifzRecordModel(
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
        teacherRemarks: record.teacherRemarks,
        isCompletedHafiz: record.isCompletedHafiz,
        completionDate: record.completionDate,
        totalParasCompleted: record.totalParasCompleted,
      );

  @override
  Future<List<HifzRecord>> getHifzRecords() async {
    if (remoteDataSource != null) {
      return remoteDataSource!.getHifzRecords();
    }
    return localDataSource.getHifzRecords();
  }

  @override
  Future<void> saveHifzRecord(HifzRecord record) async {
    final model = _toModel(record);
    if (remoteDataSource != null) {
      await remoteDataSource!.saveHifzRecord(model);
      return;
    }
    await localDataSource.saveHifzRecord(model);
  }

  @override
  Future<void> deleteHifzRecord(String recordId) async {
    if (remoteDataSource != null) {
      await remoteDataSource!.deleteHifzRecord(recordId);
      return;
    }
    await localDataSource.deleteHifzRecord(recordId);
  }
}
