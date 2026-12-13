import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/financial_transaction_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';

abstract class FinanceRemoteDataSource {
  Future<List<FeeVoucherModel>> getFeeVouchers();
  Future<List<FeeVoucherModel>> getVouchersForStudent(String studentId);
  Future<List<FinancialTransactionModel>> getTransactions();
  Future<void> submitFeePayment(String voucherId, double amountPaid);
  Future<void> addExpenseTransaction(FinancialTransactionModel transaction);
}

class FinanceRemoteDataSourceImpl implements FinanceRemoteDataSource {
  final List<FeeVoucherModel> _vouchers = [
    FeeVoucherModel(
      id: 'fvc_rem_1',
      studentId: 'st_101',
      studentName: 'Muhammad Ahmed',
      rollNumber: 'FK-101',
      month: 'August 2026',
      totalAmount: 3500.0,
      paidAmount: 3500.0,
      status: FeeStatus.paid,
      dueDate: DateTime(2026, 8, 10),
      paymentDate: DateTime(2026, 8, 5),
    ),
    FeeVoucherModel(
      id: 'fvc_rem_2',
      studentId: 'st_102',
      studentName: 'Abdullah Khan',
      rollNumber: 'FK-102',
      month: 'August 2026',
      totalAmount: 4000.0,
      paidAmount: 2000.0,
      status: FeeStatus.partial,
      dueDate: DateTime(2026, 8, 10),
      paymentDate: DateTime(2026, 8, 8),
    ),
  ];

  final List<FinancialTransactionModel> _transactions = [
    FinancialTransactionModel(
      id: 'ftx_rem_1',
      title: 'Monthly Utility Bill (Electricity)',
      category: 'Utilities',
      amount: 18500.0,
      type: TransactionType.expense,
      date: DateTime(2026, 8, 2),
      referenceNumber: 'UTIL-2026-08',
    ),
  ];

  @override
  Future<List<FeeVoucherModel>> getFeeVouchers() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return List.from(_vouchers);
  }

  @override
  Future<List<FeeVoucherModel>> getVouchersForStudent(String studentId) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return _vouchers.where((v) => v.studentId == studentId || v.rollNumber == studentId).toList();
  }

  @override
  Future<List<FinancialTransactionModel>> getTransactions() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return List.from(_transactions);
  }

  @override
  Future<void> submitFeePayment(String voucherId, double amountPaid) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final index = _vouchers.indexWhere((v) => v.id == voucherId);
    if (index != -1) {
      final old = _vouchers[index];
      final newPaid = old.paidAmount + amountPaid;
      final newStatus = newPaid >= old.totalAmount
          ? FeeStatus.paid
          : (newPaid > 0 ? FeeStatus.partial : FeeStatus.pending);
      _vouchers[index] = FeeVoucherModel(
        id: old.id,
        studentId: old.studentId,
        studentName: old.studentName,
        rollNumber: old.rollNumber,
        month: old.month,
        totalAmount: old.totalAmount,
        paidAmount: newPaid,
        status: newStatus,
        dueDate: old.dueDate,
        paymentDate: DateTime.now(),
      );
    }
  }

  @override
  Future<void> addExpenseTransaction(
      FinancialTransactionModel transaction) async {
    await Future.delayed(const Duration(milliseconds: 150));
    _transactions.add(transaction);
  }
}
