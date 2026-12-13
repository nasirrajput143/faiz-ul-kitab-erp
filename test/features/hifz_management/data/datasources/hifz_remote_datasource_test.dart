import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

void main() {
  late HifzRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = HifzRemoteDataSourceImpl();
  });

  test('should return default Hifz progress records from remote data source', () async {
    final result = await remoteDataSource.getHifzRecords();
    expect(result.length, equals(2));
    expect(result.first.studentName, equals('Muhammad Ahmed'));
  });

  test('should save new Hifz record to remote data source', () async {
    final newRecord = HifzRecordModel(
      id: 'hz_rem_103',
      studentId: 'st_103',
      studentName: 'Umar Farooq',
      rollNumber: 'FK-103',
      currentPara: 2,
      sabaq: 'Para 2 - 10 Lines',
      sabqi: 'Para 1 (Quarter)',
      manzil: 'Para 1',
      grade: HifzGrade.mumtaz,
      recordDate: DateTime.now(),
      teacherRemarks: 'Excellent effort.',
      isCompletedHafiz: false,
      totalParasCompleted: 2,
    );

    await remoteDataSource.saveHifzRecord(newRecord);
    final result = await remoteDataSource.getHifzRecords();

    expect(result.length, equals(3));
    expect(result.last.studentName, equals('Umar Farooq'));
  });
}
