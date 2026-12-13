import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

/// Phase 2: the remote datasource no longer serves hardcoded demo Hifz
/// records. Without an initialized Supabase client every call must fail
/// loudly instead of silently returning fake data.
void main() {
  late HifzRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = HifzRemoteDataSourceImpl();
  });

  test('getHifzRecords throws when Supabase is not initialized', () async {
    expect(
      () => remoteDataSource.getHifzRecords(),
      throwsA(isA<StateError>()),
    );
  });

  test('getHifzRecordsForStudent throws when Supabase is not initialized',
      () async {
    expect(
      () => remoteDataSource.getHifzRecordsForStudent('FK-101'),
      throwsA(isA<StateError>()),
    );
  });

  group('toSupabaseJson payload shaping', () {
    test(
        'omits non-uuid ids and absent columns; sends teacher_remarks (Phase 3)',
        () {
      final record = HifzRecordModel(
        id: 'hz_1',
        studentId: 'st_101',
        studentName: 'Test Student',
        rollNumber: 'FK-101',
        currentPara: 12,
        sabaq: 'Para 12',
        sabqi: 'Para 11',
        manzil: 'Para 1 - 5',
        grade: HifzGrade.mumtaz,
        recordDate: DateTime(2026, 8, 5, 10, 30),
        teacherRemarks: 'Good.',
        isCompletedHafiz: false,
        totalParasCompleted: 12,
      );

      final json = record.toSupabaseJson();

      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('student_id'), isFalse);
      expect(json['teacher_remarks'], equals('Good.'));
      expect(json.containsKey('is_completed_hafiz'), isFalse);
      expect(json.containsKey('completion_date'), isFalse);
      expect(json.containsKey('total_paras_completed'), isFalse);
      expect(json['record_date'], equals('2026-08-05'));
      expect(json['current_para'], equals(12));
    });

    test('fromJson derives completion fields from current_para', () {
      final record = HifzRecordModel.fromJson({
        'id': '123e4567-e89b-12d3-a456-426614174000',
        'student_name': 'Test Student',
        'roll_number': 'FK-101',
        'current_para': 30,
        'sabaq': 'Para 30',
        'sabqi': 'Para 29',
        'manzil': 'Para 1 - 30',
        'grade': 'mumtaz',
        'record_date': '2026-08-05',
      });

      expect(record.totalParasCompleted, equals(30));
      expect(record.isCompletedHafiz, isTrue);
    });
  });
}
