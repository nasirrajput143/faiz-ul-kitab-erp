import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_local_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/repositories/hifz_repository_impl.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_bloc.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_event.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_state.dart';

void main() {
  late HifzBloc hifzBloc;
  late HifzRepositoryImpl repository;

  HifzRecordModel record(String id, String rollNumber, int para) =>
      HifzRecordModel(
        id: id,
        studentId: 'student_$id',
        studentName: 'Test Student $id',
        rollNumber: rollNumber,
        currentPara: para,
        sabaq: 'Para $para',
        sabqi: 'Para ${para - 1}',
        manzil: 'Para 1',
        grade: HifzGrade.mumtaz,
        recordDate: DateTime(2026, 8, 5),
        totalParasCompleted: para,
      );

  setUp(() {
    // The local store starts empty (no demo data); seed it explicitly.
    repository = HifzRepositoryImpl(
      localDataSource: HifzLocalDataSourceImpl(
        initialRecords: [
          record('hifz_1', 'FK-101', 18),
          record('hifz_2', 'FK-104', 30),
          record('hifz_3', 'FK-102', 5),
        ],
      ),
    );
    hifzBloc = HifzBloc(repository: repository);
  });

  tearDown(() {
    hifzBloc.close();
  });

  test('initial state should be HifzInitial', () {
    expect(hifzBloc.state, equals(HifzInitial()));
  });

  test(
      'should emit [HifzLoading, HifzRecordsLoaded] when LoadHifzRecords is added',
      () async {
    final expectedStates = [
      HifzLoading(),
      isA<HifzRecordsLoaded>().having(
        (state) => state.records.length,
        'records count',
        equals(3),
      ),
    ];

    expectLater(hifzBloc.stream, emitsInOrder(expectedStates));

    hifzBloc.add(LoadHifzRecords());
  });

  test('should save Hifz record and emit HifzSaveSuccess', () async {
    final record = HifzRecord(
      id: 'hifz_99',
      studentId: 'st_101',
      studentName: 'Muhammad Ahmed',
      rollNumber: 'FK-101',
      currentPara: 19,
      sabaq: 'Para 19, Page 1',
      sabqi: 'Para 18',
      manzil: 'Para 13',
      grade: HifzGrade.mumtaz,
      recordDate: DateTime.now(),
      teacherRemarks: 'Good progress.',
      isCompletedHafiz: false,
      totalParasCompleted: 19,
    );

    final expectedStates = [
      HifzLoading(),
      isA<HifzSaveSuccess>(),
    ];

    expectLater(hifzBloc.stream, emitsInOrder(expectedStates));

    hifzBloc.add(SaveHifzRecordEvent(record));
  });
}
