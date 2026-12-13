import 'package:faiz_ul_kitab/features/reports_management/data/models/report_item_model.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

abstract class ReportsRemoteDataSource {
  Future<List<ReportItemModel>> getAvailableReports();
  Future<List<ReportItemModel>> filterReportsByCategory(
      ReportCategory? category);
}

class ReportsRemoteDataSourceImpl implements ReportsRemoteDataSource {
  final List<ReportItemModel> _reports = [
    ReportItemModel(
      id: 'rep_rem_001',
      title: 'Monthly Financial Audit Report',
      description: 'Comprehensive breakdown of tuition income, payroll expenses, and operational overhead.',
      category: ReportCategory.financial,
      generatedDate: DateTime.now(),
      summaryMetrics: const {
        'Total Fee Collected': 'PKR 450,000',
        'Total Expenses': 'PKR 280,000',
        'Net Operating Surplus': 'PKR 170,000',
      },
    ),
    ReportItemModel(
      id: 'rep_rem_002',
      title: 'Monthly Student & Staff Attendance Audit',
      description: 'Percentage representation of daily presence, tardiness, and leaves.',
      category: ReportCategory.attendance,
      generatedDate: DateTime.now(),
      summaryMetrics: const {
        'Overall Student Attendance': '94.2%',
        'Overall Faculty Attendance': '98.5%',
        'Average Monthly Leaves': '1.8 Days',
      },
    ),
    ReportItemModel(
      id: 'rep_rem_003',
      title: 'Hifz Para Completion Summary',
      description: 'Milestone tracking for students completing full Hifz-ul-Quran certification.',
      category: ReportCategory.academic,
      generatedDate: DateTime.now(),
      summaryMetrics: const {
        'Active Hifz Students': '42 Students',
        'Completed Huffaz (2026)': '8 Students',
        'Average Progress': '18.4 Paras',
      },
    ),
  ];

  @override
  Future<List<ReportItemModel>> getAvailableReports() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return List.from(_reports);
  }

  @override
  Future<List<ReportItemModel>> filterReportsByCategory(
      ReportCategory? category) async {
    await Future.delayed(const Duration(milliseconds: 100));
    if (category == null) return List.from(_reports);
    return _reports.where((r) => r.category == category).toList();
  }
}
