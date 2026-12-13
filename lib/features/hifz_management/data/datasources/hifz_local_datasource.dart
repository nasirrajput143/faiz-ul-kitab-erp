import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';

abstract class HifzLocalDataSource {
  Future<List<HifzRecordModel>> getHifzRecords();
  Future<void> saveHifzRecord(HifzRecordModel record);
  Future<void> deleteHifzRecord(String recordId);
}

/// In-memory Hifz store with NO seed/demo data.
///
/// Phase 2: the app reads Hifz records from Supabase. This local store only
/// exists for tests and for repository constructions without a remote
/// datasource; it starts empty so demo records can never leak into the real
/// app. Tests may pass [initialRecords] to seed it explicitly.
class HifzLocalDataSourceImpl implements HifzLocalDataSource {
  final List<HifzRecordModel> _records;

  HifzLocalDataSourceImpl({List<HifzRecordModel> initialRecords = const []})
      : _records = List.of(initialRecords);

  @override
  Future<List<HifzRecordModel>> getHifzRecords() async {
    return List.unmodifiable(_records);
  }

  @override
  Future<void> saveHifzRecord(HifzRecordModel record) async {
    // Mirror the remote semantics: only a record with an existing id is
    // updated in place; anything else is a new history row.
    final index = _records.indexWhere((r) => r.id == record.id);
    if (index != -1) {
      _records[index] = record;
    } else {
      _records.insert(0, record);
    }
  }

  @override
  Future<void> deleteHifzRecord(String recordId) async {
    _records.removeWhere((r) => r.id == recordId);
  }
}
