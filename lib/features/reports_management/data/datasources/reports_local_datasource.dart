import 'package:faiz_ul_kitab/features/reports_management/data/models/report_item_model.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

abstract class ReportsLocalDataSource {
  Future<List<ReportItemModel>> getAvailableReports();
  Future<List<ReportItemModel>> filterReportsByCategory(ReportCategory? category);
}

class ReportsLocalDataSourceImpl implements ReportsLocalDataSource {
  final List<ReportItemModel> _reports = [
    ReportItemModel(
      id: 'rep_1',
      title: 'Monthly Financial Audit Report',
      description: 'Comprehensive analysis of fee collections, dues, and monthly operational expenses.',
      category: ReportCategory.financial,
      generatedDate: DateTime.now(),
      summaryMetrics: const {
        'Fee Collections': 'PKR 1,250,000',
        'Outstanding Dues': 'PKR 185,000',
        'Expenses': 'PKR 420,000',
        'Net Profit': 'PKR 830,000',
      },
    ),
    ReportItemModel(
      id: 'rep_2',
      title: 'Hifz Academic Performance Summary',
      description: 'Progress analysis of Para completion, Huffaz achievements, and daily Sabaq evaluation ratings.',
      category: ReportCategory.academic,
      generatedDate: DateTime.now(),
      summaryMetrics: const {
        'Enrolled Students': '120',
        'Huffaz Completed': '14',
        'Avg Sabaq Lines': '14.5 lines/day',
        'Top Grade': 'Mumtaz (85%)',
      },
    ),
    ReportItemModel(
      id: 'rep_3',
      title: 'Institutional Attendance Analytics',
      description: 'Student and staff daily attendance trends across departments and classes.',
      category: ReportCategory.attendance,
      generatedDate: DateTime.now(),
      summaryMetrics: const {
        'Student Attendance': '94.5%',
        'Staff Attendance': '98.0%',
        'Late Arrivals': '12 students',
        'Leave Approved': '8 students',
      },
    ),
    ReportItemModel(
      id: 'rep_4',
      title: 'Faculty & Staff Payroll Audit',
      description: 'Departmental faculty breakdown, active designations, and salary distribution.',
      category: ReportCategory.faculty,
      generatedDate: DateTime.now(),
      summaryMetrics: const {
        'Active Faculty': '24 Members',
        'Hifz Teachers': '10 Teachers',
        'Dars-e-Nizami Scholars': '8 Scholars',
        'Payroll Status': 'Disbursed',
      },
    ),
  ];

  @override
  Future<List<ReportItemModel>> getAvailableReports() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return List.unmodifiable(_reports);
  }

  @override
  Future<List<ReportItemModel>> filterReportsByCategory(
      ReportCategory? category) async {
    await Future.delayed(const Duration(milliseconds: 150));
    if (category == null) return List.unmodifiable(_reports);
    return _reports.where((r) => r.category == category).toList();
  }
}
