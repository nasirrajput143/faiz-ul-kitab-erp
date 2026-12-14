import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/dashboard_aggregation.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/models/dashboard_stats_model.dart';

abstract class DashboardRemoteDataSource {
  Future<DashboardStatsModel> getDashboardStats();
}

/// Dashboard stats aggregated from the real Supabase tables (students,
/// teachers, attendance_records, fee_vouchers, hifz_records, notices).
///
/// Phase 2 removed the hardcoded demo numbers (850 students, 94.5%, ...).
/// Every query error propagates to the UI — including the notices query —
/// so the dashboard never silently shows invented data. An empty madrasa
/// honestly shows zeros and empty lists. The math itself lives in the
/// pure [aggregateDashboardStats] function.
class DashboardRemoteDataSourceImpl implements DashboardRemoteDataSource {
  final SupabaseClientService? supabaseService;

  DashboardRemoteDataSourceImpl({this.supabaseService});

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
  Future<DashboardStatsModel> getDashboardStats() async {
    final client = _client;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    // Attendance uses a gte/lt day range, which works whether the `date`
    // column is a Postgres date or a timestamp.
    final results = await Future.wait<dynamic>([
      client.from('students').select(
          'id, full_name, grade_or_department, is_hifz_student, admission_date, is_active'),
      client.from('teachers').select('id, status'),
      client
          .from('attendance_records')
          .select('type, status, date')
          .gte('date', _formatDate(today))
          .lt('date', _formatDate(tomorrow)),
      client.from('fee_vouchers').select(
          'student_name, roll_number, month, total_amount, paid_amount, payment_date'),
      client.from('hifz_records').select(
          'student_id, student_name, roll_number, current_para, record_date'),
      client
          .from('notices')
          .select('title, created_at')
          .order('created_at', ascending: false)
          .limit(3),
    ]);

    final noticeTitles = _rows(results[5])
        .map((row) => row['title']?.toString().trim() ?? '')
        .where((title) => title.isNotEmpty)
        .toList();

    // Pending-leave badge: best-effort only. The Phase 7 table may
    // not exist yet (SQL not run) or RLS may hide rows from this
    // role — either way the dashboard itself must still load.
    var pendingLeaveCount = 0;
    try {
      final pending = await client
          .from('leave_applications')
          .select('id')
          .eq('status', 'pending');
      pendingLeaveCount = (pending as List).length;
    } catch (_) {
      pendingLeaveCount = 0;
    }

    return aggregateDashboardStats(
      students: _rows(results[0]),
      teachers: _rows(results[1]),
      attendanceToday: _rows(results[2]),
      feeVouchers: _rows(results[3]),
      hifzRecords: _rows(results[4]),
      noticeTitles: noticeTitles,
      now: now,
      pendingLeaveCount: pendingLeaveCount,
    );
  }
}
