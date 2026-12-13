import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/financial_transaction_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';

abstract class FinanceLocalDataSource {
  Future<List<FeeVoucherModel>> getFeeVouchers();
  Future<List<FinancialTransactionModel>> getTransactions();
  Future<void> submitFeePayment(String voucherId, double amountPaid);
  Future<void> addExpenseTransaction(FinancialTransactionModel transaction);
}

class FinanceLocalDataSourceImpl implements FinanceLocalDataSource {
  final List<FeeVoucherModel> _vouchers = [
    FeeVoucherModel(
      id: 'v_101',
      studentId: 'st_101',
      studentName: 'Muhammad Ahmed',
      rollNumber: 'FK-101',
      month: 'August 2026',
      totalAmount: 5000.0,
      paidAmount: 5000.0,
      status: FeeStatus.paid,
      dueDate: DateTime(2026, 8, 10),
      paymentDate: DateTime(2026, 8, 5),
    ),
    FeeVoucherModel(
      id: 'v_102',
      studentId: 'st_102',
      studentName: 'Abdullah Khan',
      rollNumber: 'FK-102',
      month: 'August 2026',
      totalAmount: 4500.0,
      paidAmount: 2500.0,
      status: FeeStatus.partial,
      dueDate: DateTime(2026, 8, 10),
      paymentDate: DateTime(2026, 8, 8),
    ),
    FeeVoucherModel(
      id: 'v_103',
      studentId: 'st_103',
      studentName: 'Umar Farooq',
      rollNumber: 'FK-103',
      month: 'August 2026',
      totalAmount: 6000.0,
      paidAmount: 0.0,
      status: FeeStatus.overdue,
      dueDate: DateTime(2026, 8, 5),
    ),
  ];

  final List<FinancialTransactionModel> _transactions = [
    FinancialTransactionModel(
      id: 'tx_201',
      title: 'Monthly Fee Receipt - Muhammad Ahmed',
      category: 'Tuition Fee',
      amount: 5000.0,
      type: TransactionType.income,
      date: DateTime(2026, 8, 5),
      referenceNumber: 'REC-8840',
    ),
    FinancialTransactionModel(
      id: 'tx_202',
      title: 'Faculty Salaries Payment (August)',
      category: 'Staff Payroll',
      amount: 350000.0,
      type: TransactionType.expense,
      date: DateTime(2026, 8, 1),
      referenceNumber: 'PAY-1102',
    ),
    FinancialTransactionModel(
      id: 'tx_203',
      title: 'Electricity & Utility Bills',
      category: 'Utilities',
      amount: 45000.0,
      type: TransactionType.expense,
      date: DateTime(2026, 8, 3),
      referenceNumber: 'UTL-4412',
    ),
  ];

  @override
  Future<List<FeeVoucherModel>> getFeeVouchers() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return List.unmodifiable(_vouchers);
  }

  @override
  Future<List<FinancialTransactionModel>> getTransactions() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return List.unmodifiable(_transactions);
  }

  @override
  Future<void> submitFeePayment(String voucherId, double amountPaid) async {
    await Future.delayed(const Duration(milliseconds: 200));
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

      _transactions.insert(
        0,
        FinancialTransactionModel(
          id: 'tx_${DateTime.now().millisecondsSinceEpoch}',
          title: 'Fee Collection - ${old.studentName}',
          category: 'Tuition Fee',
          amount: amountPaid,
          type: TransactionType.income,
          date: DateTime.now(),
          referenceNumber: 'REC-${DateTime.now().millisecond}',
        ),
      );
    }
  }

  @override
  Future<void> addExpenseTransaction(FinancialTransactionModel transaction) async {
    await Future.delayed(const Duration(milliseconds: 200));
    _transactions.insert(0, transaction);
  }
}
