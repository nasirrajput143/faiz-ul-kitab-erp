import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';

abstract class FinanceRepository {
  Future<List<FeeVoucher>> getFeeVouchers();
  Future<List<FinancialTransaction>> getTransactions();
  Future<void> createFeeVoucher(FeeVoucher voucher);
  Future<void> submitFeePayment(String voucherId, double amountPaid);
  Future<void> deleteFeeVoucher(String voucherId);

  /// Adds any ledger entry (income or expense) despite the legacy name.
  Future<void> addExpenseTransaction(FinancialTransaction transaction);
  Future<void> deleteTransaction(String transactionId);
}
