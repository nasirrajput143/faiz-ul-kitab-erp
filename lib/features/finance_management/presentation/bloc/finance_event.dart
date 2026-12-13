import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';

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

class CreateFeeVoucherEvent extends FinanceEvent {
  final FeeVoucher voucher;
  const CreateFeeVoucherEvent(this.voucher);

  @override
  List<Object?> get props => [voucher];
}

class SubmitFeePaymentEvent extends FinanceEvent {
  final String voucherId;
  final double amountPaid;
  final PaymentMethod method;
  const SubmitFeePaymentEvent({
    required this.voucherId,
    required this.amountPaid,
    this.method = PaymentMethod.cash,
  });

  @override
  List<Object?> get props => [voucherId, amountPaid, method];
}

class DeleteFeeVoucherEvent extends FinanceEvent {
  final String voucherId;
  const DeleteFeeVoucherEvent(this.voucherId);

  @override
  List<Object?> get props => [voucherId];
}

class AddExpenseEvent extends FinanceEvent {
  final FinancialTransaction transaction;
  const AddExpenseEvent(this.transaction);

  @override
  List<Object?> get props => [transaction];
}

class DeleteTransactionEvent extends FinanceEvent {
  final String transactionId;
  const DeleteTransactionEvent(this.transactionId);

  @override
  List<Object?> get props => [transactionId];
}
