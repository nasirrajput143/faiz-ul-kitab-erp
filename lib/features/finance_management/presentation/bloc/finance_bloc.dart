import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/repositories/finance_repository.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_event.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_state.dart';

class FinanceBloc extends Bloc<FinanceEvent, FinanceState> {
  final FinanceRepository repository;

  FinanceBloc({required this.repository}) : super(FinanceInitial()) {
    on<LoadFinanceOverview>(_onLoadFinanceOverview);
    on<CreateFeeVoucherEvent>(_onCreateFeeVoucher);
    on<SubmitFeePaymentEvent>(_onSubmitFeePayment);
    on<DeleteFeeVoucherEvent>(_onDeleteFeeVoucher);
    on<AddExpenseEvent>(_onAddExpense);
    on<DeleteTransactionEvent>(_onDeleteTransaction);
  }

  void _onLoadFinanceOverview(
      LoadFinanceOverview event, Emitter<FinanceState> emit) async {
    emit(FinanceLoading());
    try {
      final vouchers = await repository.getFeeVouchers();
      final transactions = await repository.getTransactions();

      double collected = 0.0;
      double outstanding = 0.0;
      for (var v in vouchers) {
        collected += v.paidAmount;
        outstanding += v.remainingAmount;
      }

      double expenses = 0.0;
      for (var t in transactions) {
        if (t.type == TransactionType.expense) {
          expenses += t.amount;
        }
      }

      emit(FinanceOverviewLoaded(
        totalCollected: collected,
        totalOutstanding: outstanding,
        totalExpenses: expenses,
        vouchers: vouchers,
        transactions: transactions,
      ));
    } catch (e) {
      emit(FinanceError(friendlyErrorMessage(e, action: 'load finance data')));
    }
  }

  void _onCreateFeeVoucher(
      CreateFeeVoucherEvent event, Emitter<FinanceState> emit) async {
    emit(FinanceLoading());
    try {
      await repository.createFeeVoucher(event.voucher);
      add(LoadFinanceOverview());
    } catch (e) {
      emit(FinanceError(
          friendlyErrorMessage(e, action: 'create the fee voucher')));
    }
  }

  void _onSubmitFeePayment(
      SubmitFeePaymentEvent event, Emitter<FinanceState> emit) async {
    emit(FinanceLoading());
    try {
      final result = await repository.submitFeePayment(
        event.voucherId,
        event.amountPaid,
        method: event.method,
      );
      emit(FeePaymentSuccess(
        result.historyRecorded
            ? 'Fee payment recorded successfully! / ادائیگی درج ہو گئی۔'
            : 'Fee payment recorded successfully!\n'
                '$phase6bPaymentFallbackUrdu\n'
                '$phase6bPaymentFallbackEnglish',
      ));
    } catch (e) {
      emit(FinanceError(
          friendlyErrorMessage(e, action: 'record the fee payment')));
    }
  }

  void _onDeleteFeeVoucher(
      DeleteFeeVoucherEvent event, Emitter<FinanceState> emit) async {
    emit(FinanceLoading());
    try {
      await repository.deleteFeeVoucher(event.voucherId);
      add(LoadFinanceOverview());
    } catch (e) {
      emit(FinanceError(
          friendlyErrorMessage(e, action: 'delete the fee voucher')));
    }
  }

  void _onAddExpense(AddExpenseEvent event, Emitter<FinanceState> emit) async {
    emit(FinanceLoading());
    try {
      await repository.addExpenseTransaction(event.transaction);
      add(LoadFinanceOverview());
    } catch (e) {
      emit(FinanceError(friendlyErrorMessage(e, action: 'add the entry')));
    }
  }

  void _onDeleteTransaction(
      DeleteTransactionEvent event, Emitter<FinanceState> emit) async {
    emit(FinanceLoading());
    try {
      await repository.deleteTransaction(event.transactionId);
      add(LoadFinanceOverview());
    } catch (e) {
      emit(FinanceError(friendlyErrorMessage(e, action: 'delete the entry')));
    }
  }
}
