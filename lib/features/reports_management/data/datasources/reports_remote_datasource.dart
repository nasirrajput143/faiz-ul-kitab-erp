import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/models/report_item_model.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/reports_aggregation.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

abstract class ReportsRemoteDataSource {
  Future<List<ReportItemModel>> getAvailableReports();
  Future<List<ReportItemModel>> filterReportsByCategory(
      ReportCategory? category);
}

/// Reports computed from the real Supabase tables (students, teachers,
/// attendance_records, fee_vouchers, financial_transactions,
/// hifz_records).
///
/// Phase 2 removed the hardcoded demo report metrics. Every query error
/// propagates to the UI; empty tables honestly produce reports with zero
/// metrics. The math itself lives in the pure [buildReports] function.
class ReportsRemoteDataSourceImpl implements ReportsRemoteDataSource {
  final SupabaseClientService? supabaseService;

  ReportsRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  String _formatDate(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  List<Map<String, dynamic>> _rows(Object? data) {
    return (data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  @override
  Future<List<ReportItemModel>> getAvailableReports() async {
    final client = _client;
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final nextMonthStart = DateTime(now.year, now.month + 1, 1);

    // Attendance uses a gte/lt month range, which works whether the
    // `date` column is a Postgres date or a timestamp.
    final results = await Future.wait<dynamic>([
      client
          .from('students')
          .select('id, is_hifz_student, is_active, grade_or_department'),
      client.from('teachers').select('id, status, department'),
      client
          .from('attendance_records')
          .select('type, status, date')
          .gte('date', _formatDate(monthStart))
          .lt('date', _formatDate(nextMonthStart)),
      // discount/fine columns are Phase 6b; selecting * keeps this
      // working before that SQL runs (absent values count as 0).
      client
          .from('fee_vouchers')
          .select('total_amount, paid_amount, payment_date, '
              'discount_amount, late_fine_amount')
          .then((rows) => rows, onError: (Object e) async {
        if (!isPhase6bSetupMissing(e)) throw e;
        return client
            .from('fee_vouchers')
            .select('total_amount, paid_amount, payment_date');
      }),
      client
          .from('financial_transactions')
          .select('amount, type, date, category'),
      client.from('hifz_records').select(
          'student_id, student_name, roll_number, current_para, record_date'),
    ]);

    // Phase 6b tables are optional: before phase6b_finance.sql runs
    // they simply contribute no fund/payroll lines to the report.
    Future<List<Map<String, dynamic>>> optionalRows(
        Future<dynamic> query) async {
      try {
        return _rows(await query);
      } catch (e) {
        if (isPhase6bSetupMissing(e)) return const [];
        rethrow;
      }
    }

    final phase6b = await Future.wait([
      optionalRows(client.from('funds').select('id, name')),
      optionalRows(client.from('donations').select('fund_id, amount')),
      optionalRows(client.from('payslips').select('net_amount, status')),
    ]);

    return buildReports(
      students: _rows(results[0]),
      teachers: _rows(results[1]),
      attendanceThisMonth: _rows(results[2]),
      feeVouchers: _rows(results[3]),
      financialTransactions: _rows(results[4]),
      hifzRecords: _rows(results[5]),
      now: now,
      funds: phase6b[0],
      donations: phase6b[1],
      payslips: phase6b[2],
    );
  }

  @override
  Future<List<ReportItemModel>> filterReportsByCategory(
      ReportCategory? category) async {
    final reports = await getAvailableReports();
    if (category == null) return reports;
    return reports.where((r) => r.category == category).toList();
  }
}
