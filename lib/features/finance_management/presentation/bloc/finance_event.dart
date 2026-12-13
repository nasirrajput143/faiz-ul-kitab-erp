import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';

abstract class FinanceEvent extends Equatable {
  const FinanceEvent();

  @override
  List<Object?> get props => [];
}

class LoadFinanceOverview extends FinanceEvent {}

class LoadFeeVouchers extends FinanceEvent {
  final FeeStatus? statusFilter;
  const LoadFeeVouchers({this.statusFilter});

  @override
  List<Object?> get props => [statusFilter];
}

class SubmitFeePaymentEvent extends FinanceEvent {
  final String voucherId;
  final double amountPaid;
  const SubmitFeePaymentEvent({required this.voucherId, required this.amountPaid});

  @override
  List<Object?> get props => [voucherId, amountPaid];
}

class AddExpenseEvent extends FinanceEvent {
  final FinancialTransaction transaction;
  const AddExpenseEvent(this.transaction);

  @override
  List<Object?> get props => [transaction];
}
