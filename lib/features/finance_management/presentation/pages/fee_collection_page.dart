import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_text_field.dart';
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

  @override
  void dispose() {
    _voucherIdController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final amount = double.tryParse(_amountController.text.trim()) ?? 0.0;
      context.read<FinanceBloc>().add(
            SubmitFeePaymentEvent(
              voucherId: _voucherIdController.text.trim(),
              amountPaid: amount,
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fee Collection'),
      ),
      body: BlocListener<FinanceBloc, FinanceState>(
        listener: (context, state) {
          if (state is FeePaymentSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.green,
              ),
            );
            if (Navigator.of(context).canPop()) {
              context.pop();
            } else {
              context.goNamed(RouteNames.financeOverview);
            }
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
                  validator: (val) => val == null || val.trim().isEmpty
                      ? 'Please enter voucher ID or roll number'
                      : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _amountController,
                  hintText: 'Amount Paid (e.g. 5000)',
                  labelText: 'Amount (Rs.)',
                  keyboardType: TextInputType.number,
                  validator: (val) {
                    if (val == null || val.isEmpty)
                      return 'Please enter amount';
                    if (double.tryParse(val) == null)
                      return 'Invalid numeric amount';
                    return null;
                  },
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
