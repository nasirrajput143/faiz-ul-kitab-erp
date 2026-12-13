import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/repositories/finance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_bloc.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_event.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_state.dart';

class ExpenseLedgerPage extends StatelessWidget {
  const ExpenseLedgerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => FinanceBloc(
        repository: FinanceRepositoryImpl(
          localDataSource: FinanceLocalDataSourceImpl(),
          remoteDataSource: FinanceRemoteDataSourceImpl(),
        ),
      )..add(LoadFinanceOverview()),
      child: const ExpenseLedgerView(),
    );
  }
}

class ExpenseLedgerView extends StatelessWidget {
  const ExpenseLedgerView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Ledger / اخراجات کھاتہ'),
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
      body: BlocBuilder<FinanceBloc, FinanceState>(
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
            final expenses = state.transactions
                .where((t) => t.type == TransactionType.expense)
                .toList();
            final totalExpense = expenses.fold<double>(0, (sum, t) => sum + t.amount);

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const PortalHeroHeader(
                    title: 'Institutional Expense Ledger',
                    subtitle: 'Audit Trail of All Institutional Expenditures & Outflows',
                    roleBadge: 'LEDGER / روزنامچہ اخراجات',
                    icon: Icons.account_balance_wallet_rounded,
                  ),
                  const SizedBox(height: 20),

                  // Summary Card
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(18.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStatItem('Total Outflow', 'PKR ${totalExpense.toStringAsFixed(0)}', Colors.red.shade700),
                          Container(width: 1, height: 40, color: Colors.grey.shade300),
                          _buildStatItem('Transactions', '${expenses.length}', Colors.indigo),
                          Container(width: 1, height: 40, color: Colors.grey.shade300),
                          _buildStatItem('Status', 'Audited', Colors.green.shade700),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  Text(
                    'Recorded Expense Entries / مصارف فہرست',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),

                  if (expenses.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(32.0),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.receipt_long_rounded, size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              const Text('No expense transactions recorded yet.'),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    Card(
                      elevation: 1.5,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: expenses.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final tx = expenses[index];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Colors.red.shade50,
                              child: Icon(Icons.arrow_upward_rounded, color: Colors.red.shade700, size: 20),
                            ),
                            title: Text(tx.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('${tx.category} • Ref: ${tx.referenceNumber} • ${tx.date.day}/${tx.date.month}/${tx.date.year}'),
                            trailing: Text(
                              '- PKR ${tx.amount.toStringAsFixed(0)}',
                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red.shade700, fontSize: 14),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 32),
                ],
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
      ],
    );
  }
}
