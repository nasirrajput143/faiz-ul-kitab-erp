import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/financial_transaction_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';

/// Phase 2: the remote datasource no longer serves hardcoded demo
/// vouchers/transactions. Without an initialized Supabase client every
/// call must fail loudly instead of silently returning fake data.
void main() {
  late FinanceRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = FinanceRemoteDataSourceImpl();
  });

  test('getFeeVouchers throws when Supabase is not initialized', () async {
    expect(
      () => remoteDataSource.getFeeVouchers(),
      throwsA(isA<StateError>()),
    );
  });

  test('getTransactions throws when Supabase is not initialized', () async {
    expect(
      () => remoteDataSource.getTransactions(),
      throwsA(isA<StateError>()),
    );
  });

  test('submitFeePayment rejects a non-positive amount', () async {
    expect(
      () => remoteDataSource.submitFeePayment('FK-101', 0),
      throwsA(isA<Exception>()),
    );
  });

  group('toSupabaseJson payload shaping', () {
    test('voucher omits non-uuid id/student_id and sends date-only dates', () {
      final voucher = FeeVoucherModel(
        id: 'v_103',
        studentId: 'st_103',
        studentName: 'Test Student',
        rollNumber: 'FK-103',
        month: 'August 2026',
        totalAmount: 6000,
        paidAmount: 0,
        status: FeeStatus.pending,
        dueDate: DateTime(2026, 8, 10, 15, 30),
      );

      final json = voucher.toSupabaseJson();

      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('student_id'), isFalse);
      expect(json['due_date'], equals('2026-08-10'));
      expect(json['payment_date'], isNull);
      expect(json['status'], equals('pending'));
    });

    test('voucher keeps uuid id/student_id', () {
      const uuid = '123e4567-e89b-12d3-a456-426614174000';
      final voucher = FeeVoucherModel(
        id: uuid,
        studentId: uuid,
        studentName: 'Test Student',
        rollNumber: 'FK-103',
        month: 'August 2026',
        totalAmount: 6000,
        paidAmount: 6000,
        status: FeeStatus.paid,
        dueDate: DateTime(2026, 8, 10),
        paymentDate: DateTime(2026, 8, 5, 9, 15),
      );

      final json = voucher.toSupabaseJson();

      expect(json['id'], equals(uuid));
      expect(json['student_id'], equals(uuid));
      expect(json['payment_date'], equals('2026-08-05'));
    });

    test('transaction omits non-uuid id and sends date-only date', () {
      final transaction = FinancialTransactionModel(
        id: 'tx_201',
        title: 'Electricity Bill',
        category: 'Utilities',
        amount: 18500,
        type: TransactionType.expense,
        date: DateTime(2026, 8, 2, 23, 59),
        referenceNumber: 'UTIL-2026-08',
      );

      final json = transaction.toSupabaseJson();

      expect(json.containsKey('id'), isFalse);
      expect(json['date'], equals('2026-08-02'));
      expect(json['type'], equals('expense'));
    });
  });
}
