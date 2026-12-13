import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';

abstract class FinanceRepository {
  Future<List<FeeVoucher>> getFeeVouchers();
  Future<List<FinancialTransaction>> getTransactions();
  Future<void> submitFeePayment(String voucherId, double amountPaid);
  Future<void> addExpenseTransaction(FinancialTransaction transaction);
}
