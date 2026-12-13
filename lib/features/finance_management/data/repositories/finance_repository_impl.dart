import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/financial_transaction_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/repositories/finance_repository.dart';

/// Phase 2: when a remote datasource is present it is the only source of
/// truth and its errors propagate to the UI. The local store is used only
/// when no remote datasource was provided (tests). Previously every remote
/// failure silently fell back to demo vouchers/transactions.
class FinanceRepositoryImpl implements FinanceRepository {
  final FinanceLocalDataSource localDataSource;
  final FinanceRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  FinanceRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  FeeVoucherModel _voucherToModel(FeeVoucher voucher) => FeeVoucherModel(
        id: voucher.id,
        studentId: voucher.studentId,
        studentName: voucher.studentName,
        rollNumber: voucher.rollNumber,
        month: voucher.month,
        totalAmount: voucher.totalAmount,
        paidAmount: voucher.paidAmount,
        status: voucher.status,
        dueDate: voucher.dueDate,
        paymentDate: voucher.paymentDate,
        discountAmount: voucher.discountAmount,
        discountReason: voucher.discountReason,
        lateFineAmount: voucher.lateFineAmount,
        lateFineReason: voucher.lateFineReason,
        classId: voucher.classId,
      );

  FinancialTransactionModel _transactionToModel(
          FinancialTransaction transaction) =>
      FinancialTransactionModel(
        id: transaction.id,
        title: transaction.title,
        category: transaction.category,
        amount: transaction.amount,
        type: transaction.type,
        date: transaction.date,
        referenceNumber: transaction.referenceNumber,
      );

  @override
  Future<List<FeeVoucher>> getFeeVouchers() async {
    if (remoteDataSource != null) {
      return remoteDataSource!.getFeeVouchers();
    }
    return localDataSource.getFeeVouchers();
  }

  @override
  Future<List<FinancialTransaction>> getTransactions() async {
    if (remoteDataSource != null) {
      return remoteDataSource!.getTransactions();
    }
    return localDataSource.getTransactions();
  }

  @override
  Future<void> createFeeVoucher(FeeVoucher voucher) async {
    final model = _voucherToModel(voucher);
    if (remoteDataSource != null) {
      await remoteDataSource!.createFeeVoucher(model);
      return;
    }
    await localDataSource.createFeeVoucher(model);
  }

  @override
  Future<FeePaymentResult> submitFeePayment(
    String voucherId,
    double amountPaid, {
    PaymentMethod method = PaymentMethod.cash,
  }) async {
    if (remoteDataSource != null) {
      return remoteDataSource!
          .submitFeePayment(voucherId, amountPaid, method: method);
    }
    return localDataSource.submitFeePayment(voucherId, amountPaid,
        method: method);
  }

  @override
  Future<void> deleteFeeVoucher(String voucherId) async {
    if (remoteDataSource != null) {
      await remoteDataSource!.deleteFeeVoucher(voucherId);
      return;
    }
    await localDataSource.deleteFeeVoucher(voucherId);
  }

  @override
  Future<void> addExpenseTransaction(FinancialTransaction transaction) async {
    final model = _transactionToModel(transaction);
    if (remoteDataSource != null) {
      await remoteDataSource!.addExpenseTransaction(model);
      return;
    }
    await localDataSource.addExpenseTransaction(model);
  }

  @override
  Future<void> deleteTransaction(String transactionId) async {
    if (remoteDataSource != null) {
      await remoteDataSource!.deleteTransaction(transactionId);
      return;
    }
    await localDataSource.deleteTransaction(transactionId);
  }
}
