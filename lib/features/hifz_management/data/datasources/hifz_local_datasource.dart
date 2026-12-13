import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

abstract class HifzLocalDataSource {
  Future<List<HifzRecordModel>> getHifzRecords();
  Future<void> saveHifzRecord(HifzRecordModel record);
}

class HifzLocalDataSourceImpl implements HifzLocalDataSource {
  final List<HifzRecordModel> _records = [
    HifzRecordModel(
      id: 'hifz_1',
      studentId: 'st_101',
      studentName: 'Muhammad Ahmed',
      rollNumber: 'FK-101',
      currentPara: 18,
      sabaq: 'Para 18, Page 12 (15 lines)',
      sabqi: 'Para 18, Page 1 to 11',
      manzil: 'Para 12 (Quarter 1)',
      grade: HifzGrade.mumtaz,
      recordDate: DateTime.now(),
      teacherRemarks: 'Excellent tajweed and fluency.',
      isCompletedHafiz: false,
      totalParasCompleted: 18,
    ),
    HifzRecordModel(
      id: 'hifz_2',
      studentId: 'st_104',
      studentName: 'Hamza Khan',
      rollNumber: 'FK-104',
      currentPara: 30,
      sabaq: 'Para 30 Completed (Full Quran)',
      sabqi: 'Para 29 to 30',
      manzil: 'Para 1 to 30 Revision',
      grade: HifzGrade.mumtaz,
      recordDate: DateTime.now().subtract(const Duration(days: 15)),
      teacherRemarks: 'MashaAllah, completed full Quran Hifz with Distinction!',
      isCompletedHafiz: true,
      completionDate: DateTime.now().subtract(const Duration(days: 15)),
      totalParasCompleted: 30,
    ),
    HifzRecordModel(
      id: 'hifz_3',
      studentId: 'st_102',
      studentName: 'Abdullah Khan',
      rollNumber: 'FK-102',
      currentPara: 5,
      sabaq: 'Para 5, Page 3 (10 lines)',
      sabqi: 'Para 5, Page 1 to 2',
      manzil: 'Para 2 (Full)',
      grade: HifzGrade.jayyidJiddan,
      recordDate: DateTime.now(),
      teacherRemarks: 'Good progress. Needs practice on Sabqi.',
      isCompletedHafiz: false,
      totalParasCompleted: 5,
    ),
  ];

  @override
  Future<List<HifzRecordModel>> getHifzRecords() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return List.unmodifiable(_records);
  }

  @override
  Future<void> saveHifzRecord(HifzRecordModel record) async {
    await Future.delayed(const Duration(milliseconds: 200));
    final index = _records.indexWhere((r) => r.studentId == record.studentId);
    if (index != -1) {
      _records[index] = record;
    } else {
      _records.add(record);
    }
  }
}
