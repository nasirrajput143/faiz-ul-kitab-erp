import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/financial_transaction_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/repositories/finance_repository.dart';

class FinanceRepositoryImpl implements FinanceRepository {
  final FinanceLocalDataSource localDataSource;
  final FinanceRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  FinanceRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  @override
  Future<List<FeeVoucher>> getFeeVouchers() async {
    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteVouchers = await remoteDataSource!.getFeeVouchers();
        return remoteVouchers;
      } catch (_) {
        return await localDataSource.getFeeVouchers();
      }
    }
    return await localDataSource.getFeeVouchers();
  }

  @override
  Future<List<FinancialTransaction>> getTransactions() async {
    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteTx = await remoteDataSource!.getTransactions();
        return remoteTx;
      } catch (_) {
        return await localDataSource.getTransactions();
      }
    }
    return await localDataSource.getTransactions();
  }

  @override
  Future<void> submitFeePayment(String voucherId, double amountPaid) async {
    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        await remoteDataSource!.submitFeePayment(voucherId, amountPaid);
      } catch (_) {}
    }
    await localDataSource.submitFeePayment(voucherId, amountPaid);
  }

  @override
  Future<void> addExpenseTransaction(FinancialTransaction transaction) async {
    final model = FinancialTransactionModel(
      id: transaction.id,
      title: transaction.title,
      category: transaction.category,
      amount: transaction.amount,
      type: transaction.type,
      date: transaction.date,
      referenceNumber: transaction.referenceNumber,
    );

    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        await remoteDataSource!.addExpenseTransaction(model);
      } catch (_) {}
    }
    await localDataSource.addExpenseTransaction(model);
  }
}
