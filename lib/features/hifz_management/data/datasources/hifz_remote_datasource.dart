import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

abstract class HifzRemoteDataSource {
  Future<List<HifzRecordModel>> getHifzRecords();
  Future<List<HifzRecordModel>> getHifzRecordsForStudent(String studentId);
  Future<void> saveHifzRecord(HifzRecordModel record);
}

class HifzRemoteDataSourceImpl implements HifzRemoteDataSource {
  final List<HifzRecordModel> _records = [
    HifzRecordModel(
      id: 'hz_rem_101',
      studentId: 'st_101',
      studentName: 'Muhammad Ahmed',
      rollNumber: 'FK-101',
      currentPara: 12,
      sabaq: 'Para 12 - 15 Lines (Half Page)',
      sabqi: 'Para 11 (Quarter Para)',
      manzil: 'Para 1 - 5',
      grade: HifzGrade.mumtaz,
      recordDate: DateTime.now(),
      teacherRemarks: 'Daily Sabaq clear.',
      isCompletedHafiz: false,
      totalParasCompleted: 12,
    ),
    HifzRecordModel(
      id: 'hz_rem_102',
      studentId: 'st_102',
      studentName: 'Abdullah Khan',
      rollNumber: 'FK-102',
      currentPara: 5,
      sabaq: 'Para 5 - 10 Lines',
      sabqi: 'Para 4 (Half Para)',
      manzil: 'Para 1 - 2',
      grade: HifzGrade.jayyidJiddan,
      recordDate: DateTime.now(),
      teacherRemarks: 'Requires revision in Manzil.',
      isCompletedHafiz: false,
      totalParasCompleted: 5,
    ),
  ];

  @override
  Future<List<HifzRecordModel>> getHifzRecords() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return List.from(_records);
  }

  @override
  Future<List<HifzRecordModel>> getHifzRecordsForStudent(String studentId) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return _records.where((r) => r.studentId == studentId || r.rollNumber == studentId).toList();
  }

  @override
  Future<void> saveHifzRecord(HifzRecordModel record) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final index = _records.indexWhere((r) => r.studentId == record.studentId);
    if (index != -1) {
      _records[index] = record;
    } else {
      _records.add(record);
    }
  }
}
