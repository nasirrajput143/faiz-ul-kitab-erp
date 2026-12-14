import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_text_field.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/repositories/finance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_bloc.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_event.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_state.dart';

class FeeCollectionPage extends StatelessWidget {
  const FeeCollectionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => FinanceBloc(
        repository: FinanceRepositoryImpl(
          localDataSource: FinanceLocalDataSourceImpl(),
          remoteDataSource: FinanceRemoteDataSourceImpl(),
        ),
      ),
      child: const FeeCollectionView(),
    );
  }
}

class FeeCollectionView extends StatefulWidget {
  const FeeCollectionView({super.key});

  @override
  State<FeeCollectionView> createState() => _FeeCollectionViewState();
}

class _FeeCollectionViewState extends State<FeeCollectionView> {
  final _formKey = GlobalKey<FormState>();
  final _voucherIdController = TextEditingController();
  final _amountController = TextEditingController();
  PaymentMethod _method = PaymentMethod.cash;

  @override
  void dispose() {
    _voucherIdController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  /// After a successful payment, fetch the updated voucher (matched by
  /// the entered voucher ID or roll number) and offer to print/share its
  /// receipt. Any lookup failure falls back to the plain success flow.
  Future<void> _onPaymentSuccess(String message) async {
    final key = _voucherIdController.text.trim();
    try {
      final vouchers = await FinanceRemoteDataSourceImpl().getFeeVouchers();
      final matches = vouchers
          .where((v) => v.id == key || v.rollNumber == key)
          .toList()
        ..sort((a, b) =>
            (b.paymentDate ?? b.dueDate).compareTo(a.paymentDate ?? a.dueDate));
      if (!mounted) return;
      if (matches.isEmpty) throw StateError('Voucher not found');
      final voucher = matches.first;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Payment Recorded / ادائیگی درج ہو گئی'),
          content: Text(
            '$message\n\n${voucher.studentName} (${voucher.rollNumber})\n'
            'Paid: ${formatPkr(voucher.paidAmount)} of '
            '${formatPkr(voucher.payableAmount)}'
            '${voucher.hasDiscount ? '\nDiscount: ${formatPkr(voucher.discountAmount)}' : ''}'
            '${voucher.hasLateFine ? '\nLate fine: ${formatPkr(voucher.lateFineAmount)}' : ''}',
          ),
          actions: [
            TextButton.icon(
              onPressed: () => shareFeeReceipt(dialogContext, voucher),
              icon: const Icon(Icons.share_rounded),
              label: const Text('Share Receipt'),
            ),
            TextButton.icon(
              onPressed: () => printFeeReceipt(dialogContext, voucher),
              icon: const Icon(Icons.print_rounded),
              label: const Text('Print Receipt'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.green),
      );
    }
    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      context.pop();
    } else {
      context.goNamed(RouteNames.financeOverview);
    }
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final amount =
          double.tryParse(_amountController.text.trim().replaceAll(',', '')) ??
              0.0;
      context.read<FinanceBloc>().add(
            SubmitFeePaymentEvent(
              voucherId: _voucherIdController.text.trim(),
              amountPaid: amount,
              method: _method,
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('collect_fee')),
      ),
      body: BlocListener<FinanceBloc, FinanceState>(
        listener: (context, state) {
          if (state is FeePaymentSuccess) {
            _onPaymentSuccess(state.message);
          } else if (state is FinanceError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Collect Student Fee',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 20),
                AppTextField(
                  controller: _voucherIdController,
                  hintText: 'Enter voucher ID or student roll number',
                  labelText: 'Voucher ID or Roll Number',
                  validator: (val) => requiredFieldValidator(val,
                      label: 'Voucher ID or roll number'),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _amountController,
                  hintText: 'Amount Paid (e.g. 5000)',
                  labelText: 'Amount (PKR)',
                  keyboardType: TextInputType.number,
                  // Positive amount here; the overpayment block
                  // (amount > remaining balance) is enforced in the
                  // datasource against the live voucher.
                  validator: (val) => feePaymentValidator(val),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<PaymentMethod>(
                  initialValue: _method,
                  decoration: const InputDecoration(
                    labelText: 'Payment Method / ادائیگی کا طریقہ',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final method in PaymentMethod.values)
                      DropdownMenuItem(
                        value: method,
                        child: Text(method.label),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _method = value ?? _method),
                ),
                const SizedBox(height: 28),
                BlocBuilder<FinanceBloc, FinanceState>(
                  builder: (context, state) {
                    return SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        text: 'Submit Fee Payment',
                        icon: Icons.payments_rounded,
                        isLoading: state is FinanceLoading,
                        onPressed: _submit,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
