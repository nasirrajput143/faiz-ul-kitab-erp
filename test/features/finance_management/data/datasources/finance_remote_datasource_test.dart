import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/financial_transaction_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';

void main() {
  late FinanceRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = FinanceRemoteDataSourceImpl();
  });

  test('should return default fee vouchers from remote data source', () async {
    final result = await remoteDataSource.getFeeVouchers();
    expect(result.length, equals(2));
    expect(result.first.studentName, equals('Muhammad Ahmed'));
  });

  test('should return default financial transactions from remote data source', () async {
    final result = await remoteDataSource.getTransactions();
    expect(result.length, equals(1));
    expect(result.first.category, equals('Utilities'));
  });

  test('should submit fee payment to remote data source', () async {
    await remoteDataSource.submitFeePayment('fvc_rem_2', 2000.0);
    final result = await remoteDataSource.getFeeVouchers();
    final updated = result.firstWhere((v) => v.id == 'fvc_rem_2');

    expect(updated.paidAmount, equals(4000.0));
    expect(updated.status, equals(FeeStatus.paid));
  });

  test('should add new expense transaction to remote data source', () async {
    final newExpense = FinancialTransactionModel(
      id: 'ftx_rem_2',
      title: 'Teacher Salary Disbursement',
      category: 'Payroll',
      amount: 150000.0,
      type: TransactionType.expense,
      date: DateTime.now(),
      referenceNumber: 'PAY-2026-08',
    );

    await remoteDataSource.addExpenseTransaction(newExpense);
    final result = await remoteDataSource.getTransactions();

    expect(result.length, equals(2));
    expect(result.last.title, equals('Teacher Salary Disbursement'));
  });
}
