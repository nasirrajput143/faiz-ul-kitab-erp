import 'package:faiz_ul_kitab/features/reports_management/data/models/report_item_model.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

abstract class ReportsLocalDataSource {
  Future<List<ReportItemModel>> getAvailableReports();
  Future<List<ReportItemModel>> filterReportsByCategory(
      ReportCategory? category);
}

/// In-memory reports store with NO seed/demo data.
///
/// Phase 2: the app computes reports from Supabase. This local store only
/// exists for tests and for repository constructions without a remote
/// datasource; it starts empty so demo metrics can never leak into the
/// real app. Tests may pass [initialReports] to seed it explicitly.
class ReportsLocalDataSourceImpl implements ReportsLocalDataSource {
  final List<ReportItemModel> _reports;

  ReportsLocalDataSourceImpl({
    List<ReportItemModel> initialReports = const [],
  }) : _reports = List.of(initialReports);

  @override
  Future<List<ReportItemModel>> getAvailableReports() async {
    return List.unmodifiable(_reports);
  }

  @override
  Future<List<ReportItemModel>> filterReportsByCategory(
      ReportCategory? category) async {
    if (category == null) return List.unmodifiable(_reports);
    return _reports.where((r) => r.category == category).toList();
  }
}
