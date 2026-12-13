import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

abstract class ReportsRepository {
  Future<List<ReportItem>> getAvailableReports();
  Future<List<ReportItem>> filterReportsByCategory(ReportCategory? category);
}
