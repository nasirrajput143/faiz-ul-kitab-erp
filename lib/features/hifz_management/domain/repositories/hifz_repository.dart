import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

abstract class HifzRepository {
  Future<List<HifzRecord>> getHifzRecords();
  Future<void> saveHifzRecord(HifzRecord record);
  Future<void> deleteHifzRecord(String recordId);
}
