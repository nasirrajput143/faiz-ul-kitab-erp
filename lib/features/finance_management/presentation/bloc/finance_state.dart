import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';

abstract class FinanceState extends Equatable {
  const FinanceState();

  @override
  List<Object?> get props => [];
}

class FinanceInitial extends FinanceState {}

class FinanceLoading extends FinanceState {}

class FinanceOverviewLoaded extends FinanceState {
  final double totalCollected;
  final double totalOutstanding;
  final double totalExpenses;
  final List<FeeVoucher> vouchers;
  final List<FinancialTransaction> transactions;

  const FinanceOverviewLoaded({
    required this.totalCollected,
    required this.totalOutstanding,
    required this.totalExpenses,
    required this.vouchers,
    required this.transactions,
  });

  @override
  List<Object?> get props => [
        totalCollected,
        totalOutstanding,
        totalExpenses,
        vouchers,
        transactions,
      ];
}

class FeePaymentSuccess extends FinanceState {
  final String message;
  const FeePaymentSuccess(this.message);

  @override
  List<Object?> get props => [message];
}

class FinanceError extends FinanceState {
  final String message;
  const FinanceError(this.message);

  @override
  List<Object?> get props => [message];
}
