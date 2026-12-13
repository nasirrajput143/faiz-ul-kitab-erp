import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/datasources/reports_local_datasource.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/datasources/reports_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/models/report_item_model.dart';
import 'package:faiz_ul_kitab/features/reports_management/data/reports_aggregation.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

/// Phase 2: the remote datasource computes reports from real Supabase
/// tables and no longer serves hardcoded demo metrics. Without an
/// initialized Supabase client it must fail loudly instead of silently
/// returning fake data.
void main() {
  late ReportsRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = ReportsRemoteDataSourceImpl();
  });

  test(
      'getAvailableReports throws when Supabase is not initialized (no demo fallback)',
      () async {
    expect(
      () => remoteDataSource.getAvailableReports(),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });

  test('filterReportsByCategory throws when Supabase is not initialized',
      () async {
    expect(
      () => remoteDataSource.filterReportsByCategory(ReportCategory.attendance),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });

  test('buildReports returns zero-metric reports for empty tables', () {
    final now = DateTime(2026, 12, 13);
    final reports = buildReports(
      students: const [],
      teachers: const [],
      attendanceThisMonth: const [],
      feeVouchers: const [],
      financialTransactions: const [],
      hifzRecords: const [],
      now: now,
    );

    expect(reports.length, equals(4));
    expect(reports.map((r) => r.category), containsAll(ReportCategory.values));
    expect(reports.every((r) => r.generatedDate == now), isTrue);

    final financial =
        reports.firstWhere((r) => r.category == ReportCategory.financial);
    expect(financial.summaryMetrics['Fee Collected (Total)'], equals('PKR 0'));
    expect(financial.summaryMetrics['Outstanding Dues'], equals('PKR 0'));
    expect(financial.summaryMetrics['Net (Fees + Other Income - Expenses)'],
        equals('PKR 0'));
  });

  test('buildReports computes financial and faculty metrics from rows', () {
    final reports = buildReports(
      students: const [
        {'is_active': true, 'is_hifz_student': true},
        {'is_active': true, 'is_hifz_student': false},
      ],
      teachers: const [
        {'status': 'Active', 'department': 'Hifz'},
        {'status': 'Active', 'department': 'Hifz'},
        {'status': 'On Leave', 'department': 'Dars-e-Nizami'},
      ],
      attendanceThisMonth: const [],
      feeVouchers: const [
        {
          'total_amount': 5000,
          'paid_amount': 5000,
          'payment_date': '2026-12-05',
        },
        {
          'total_amount': 5000,
          'paid_amount': 2000,
          'payment_date': '2026-11-05',
        },
      ],
      financialTransactions: const [
        {'amount': 10000, 'type': 'income', 'category': 'Donation'},
        // Fee receipt logged by finance: must not double-count in net.
        {'amount': 5000, 'type': 'income', 'category': 'Tuition Fee'},
        {'amount': 3000, 'type': 'expense'},
      ],
      hifzRecords: const [],
      now: DateTime(2026, 12, 13),
    );

    final financial =
        reports.firstWhere((r) => r.category == ReportCategory.financial);
    expect(
        financial.summaryMetrics['Fee Collected (Total)'], equals('PKR 7,000'));
    expect(financial.summaryMetrics['Fee Collected (This Month)'],
        equals('PKR 5,000'));
    expect(financial.summaryMetrics['Outstanding Dues'], equals('PKR 3,000'));
    expect(financial.summaryMetrics['Net (Fees + Other Income - Expenses)'],
        equals('PKR 14,000'));

    final faculty =
        reports.firstWhere((r) => r.category == ReportCategory.faculty);
    expect(faculty.summaryMetrics['Total Teachers'], equals('3'));
    expect(faculty.summaryMetrics['Active Teachers'], equals('2'));
    expect(faculty.summaryMetrics['By Department'],
        equals('Hifz: 2, Dars-e-Nizami: 1'));

    final academic =
        reports.firstWhere((r) => r.category == ReportCategory.academic);
    expect(academic.summaryMetrics['Active Hifz Students'], equals('1'));
  });

  test('local store starts empty and filters seeded reports', () async {
    expect(await ReportsLocalDataSourceImpl().getAvailableReports(), isEmpty);

    final seeded = ReportsLocalDataSourceImpl(initialReports: [
      ReportItemModel(
        id: 'seed_financial',
        title: 'Seeded Financial',
        description: 'Seeded for tests.',
        category: ReportCategory.financial,
        generatedDate: DateTime(2026, 12, 13),
        summaryMetrics: const {'Fee Collected (Total)': 'PKR 0'},
      ),
    ]);
    expect((await seeded.getAvailableReports()).length, equals(1));
    expect(
        (await seeded.filterReportsByCategory(ReportCategory.financial)).length,
        equals(1));
    expect(
        await seeded.filterReportsByCategory(ReportCategory.faculty), isEmpty);
    expect((await seeded.filterReportsByCategory(null)).length, equals(1));
  });
}
