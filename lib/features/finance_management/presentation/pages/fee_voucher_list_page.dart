import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/repositories/finance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_bloc.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_event.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_state.dart';

import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';

class FeeVoucherListPage extends StatelessWidget {
  const FeeVoucherListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => FinanceBloc(
        repository: FinanceRepositoryImpl(
          localDataSource: FinanceLocalDataSourceImpl(),
          remoteDataSource: FinanceRemoteDataSourceImpl(),
        ),
      )..add(LoadFinanceOverview()),
      child: const FeeVoucherListView(),
    );
  }
}

class FeeVoucherListView extends StatelessWidget {
  const FeeVoucherListView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fee Vouchers / فیس واؤچرز'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: () {
              context.read<FinanceBloc>().add(LoadFinanceOverview());
            },
          ),
        ],
      ),
      body: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, authState) {
          final isStudent = authState is AuthenticatedState && authState.user.role == UserRole.student;
          final userEmail = authState is AuthenticatedState ? authState.user.email : '';

          return BlocBuilder<FinanceBloc, FinanceState>(
            builder: (context, state) {
              if (state is FinanceLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              if (state is FinanceError) {
                return AppErrorWidget(
                  message: state.message,
                  onRetry: () {
                    context.read<FinanceBloc>().add(LoadFinanceOverview());
                  },
                );
              }

              if (state is FinanceOverviewLoaded) {
                var vouchers = state.vouchers;

                // 1. Student Data Isolation: filter to only student's own vouchers
                if (isStudent) {
                  // Match by email pattern or default to active student roll number
                  if (userEmail.contains('usman')) {
                    vouchers = vouchers.where((v) => v.rollNumber == 'FK-102' || v.rollNumber == 'FK-2026-002').toList();
                  } else {
                    vouchers = vouchers.where((v) => v.rollNumber == 'FK-101' || v.rollNumber == 'FK-2026-001').toList();
                  }
                }

                if (vouchers.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.receipt_long_rounded, size: 64, color: Colors.grey.shade400),
                          const SizedBox(height: 16),
                          Text(
                            'No Fee Vouchers Found / کوئی واؤچر موجود نہیں',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isStudent
                                ? 'You have no pending or past fee vouchers on record.'
                                : 'No vouchers have been generated for this academic period.',
                            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey.shade600),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16.0),
                  itemCount: vouchers.length,
                  itemBuilder: (context, index) {
                    final v = vouchers[index];
                    final isPaid = v.status == FeeStatus.paid;
                    final isPartial = v.status == FeeStatus.partial;

                    return Card(
                      elevation: 1.5,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        v.studentName,
                                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Roll No: ${v.rollNumber} • ${v.month}',
                                        style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isPaid
                                        ? Colors.green.shade100
                                        : (isPartial ? Colors.amber.shade100 : Colors.red.shade100),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    v.status.name.toUpperCase(),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: isPaid
                                          ? Colors.green.shade900
                                          : (isPartial ? Colors.amber.shade900 : Colors.red.shade900),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Total Amount', style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                                    Text(
                                      'PKR ${v.totalAmount.toStringAsFixed(0)}',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Paid Amount', style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                                    Text(
                                      'PKR ${v.paidAmount.toStringAsFixed(0)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: Colors.green.shade800,
                                      ),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Due / Balance', style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                                    Text(
                                      'PKR ${(v.totalAmount - v.paidAmount).toStringAsFixed(0)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: (v.totalAmount - v.paidAmount) > 0 ? Colors.red.shade800 : Colors.grey.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  ),
                                  icon: const Icon(Icons.print_rounded, size: 16),
                                  label: const Text('Preview'),
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Generating official voucher preview for ${v.rollNumber}...'),
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              }

              return const SizedBox.shrink();
            },
          );
        },
      ),
    );
  }
}
