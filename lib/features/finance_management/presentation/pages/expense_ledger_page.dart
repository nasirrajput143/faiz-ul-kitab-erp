import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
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

class ExpenseLedgerView extends StatefulWidget {
  const ExpenseLedgerView({super.key});

  @override
  State<ExpenseLedgerView> createState() => _ExpenseLedgerViewState();
}

class _ExpenseLedgerViewState extends State<ExpenseLedgerView> {
  String _searchQuery = '';

  void _showAddEntryDialog(BuildContext context) {
    final bloc = context.read<FinanceBloc>();
    final titleController = TextEditingController();
    final categoryController = TextEditingController();
    final amountController = TextEditingController();
    final referenceController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var selectedType = TransactionType.expense;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add Entry / نیا اندراج'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'Title'),
                    validator: (val) =>
                        requiredFieldValidator(val, label: 'Title'),
                  ),
                  TextFormField(
                    controller: categoryController,
                    decoration: const InputDecoration(labelText: 'Category'),
                    validator: (val) =>
                        requiredFieldValidator(val, label: 'Category'),
                  ),
                  TextFormField(
                    controller: amountController,
                    decoration:
                        const InputDecoration(labelText: 'Amount (PKR)'),
                    keyboardType: TextInputType.number,
                    validator: (val) => positiveAmountValidator(val),
                  ),
                  DropdownButtonFormField<TransactionType>(
                    value: selectedType,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(
                        value: TransactionType.expense,
                        child: Text('Expense'),
                      ),
                      DropdownMenuItem(
                        value: TransactionType.income,
                        child: Text('Income'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selectedType = value);
                      }
                    },
                  ),
                  TextFormField(
                    controller: referenceController,
                    decoration: const InputDecoration(
                        labelText: 'Reference (optional)'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                final reference = referenceController.text.trim();
                final stamp = DateTime.now().millisecondsSinceEpoch.toString();
                bloc.add(AddExpenseEvent(FinancialTransaction(
                  id: '',
                  title: titleController.text.trim(),
                  category: categoryController.text.trim(),
                  amount: double.parse(amountController.text.trim()),
                  type: selectedType,
                  date: DateTime.now(),
                  referenceNumber: reference.isNotEmpty
                      ? reference
                      : 'REF-${stamp.substring(stamp.length - 6)}',
                )));
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteEntry(
      BuildContext context, FinancialTransaction transaction) {
    final bloc = context.read<FinanceBloc>();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Entry?'),
        content: Text(
            'Delete "${transaction.title}" (${formatPkr(transaction.amount)})? '
            'This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              bloc.add(DeleteTransactionEvent(transaction.id));
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        final role =
            authState is AuthenticatedState ? authState.user.role : null;
        final canManage = role == UserRole.admin ||
            role == UserRole.principal ||
            role == UserRole.accountant;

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
          floatingActionButton: canManage
              ? FloatingActionButton.extended(
                  onPressed: () => _showAddEntryDialog(context),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Entry'),
                )
              : null,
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
                final allExpenses = state.transactions
                    .where((t) => t.type == TransactionType.expense)
                    .toList();
                final totalExpense =
                    allExpenses.fold<double>(0, (sum, t) => sum + t.amount);
                final query = _searchQuery.trim().toLowerCase();
                final expenses = query.isEmpty
                    ? allExpenses
                    : allExpenses.where((t) {
                        return t.title.toLowerCase().contains(query) ||
                            t.category.toLowerCase().contains(query) ||
                            t.referenceNumber.toLowerCase().contains(query) ||
                            t.amount.toStringAsFixed(0).contains(query) ||
                            '${t.date.day}/${t.date.month}/${t.date.year}'
                                .contains(query);
                      }).toList();

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const PortalHeroHeader(
                        title: 'Institutional Expense Ledger',
                        subtitle: 'All Institutional Expenditures & Outflows',
                        roleBadge: 'LEDGER / روزنامچہ اخراجات',
                        icon: Icons.account_balance_wallet_rounded,
                      ),
                      const SizedBox(height: 20),

                      // Summary Card
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(18.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildStatItem('Total Outflow',
                                  formatPkr(totalExpense), Colors.red.shade700),
                              Container(
                                  width: 1,
                                  height: 40,
                                  color: Colors.grey.shade300),
                              _buildStatItem('Transactions',
                                  '${allExpenses.length}', Colors.indigo),
                              Container(
                                  width: 1,
                                  height: 40,
                                  color: Colors.grey.shade300),
                              _buildStatItem(
                                  'Status', 'Recorded', Colors.green.shade700),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      Text(
                        'Recorded Expense Entries / مصارف فہرست',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: const InputDecoration(
                          hintText:
                              'Search title, category, reference, amount or date / تلاش کریں',
                          prefixIcon: Icon(Icons.search_rounded),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (value) =>
                            setState(() => _searchQuery = value),
                      ),
                      const SizedBox(height: 12),

                      if (expenses.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(32.0),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(Icons.receipt_long_rounded,
                                      size: 48, color: Colors.grey.shade400),
                                  const SizedBox(height: 12),
                                  Text(allExpenses.isEmpty
                                      ? 'No expense transactions recorded yet.'
                                      : 'No entries match your search / تلاش سے کوئی اندراج نہیں ملا'),
                                ],
                              ),
                            ),
                          ),
                        )
                      else
                        Card(
                          elevation: 1.5,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: expenses.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final tx = expenses[index];
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: Colors.red.shade50,
                                  child: Icon(Icons.arrow_upward_rounded,
                                      color: Colors.red.shade700, size: 20),
                                ),
                                title: Text(tx.title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                    '${tx.category} • Ref: ${tx.referenceNumber} • ${tx.date.day}/${tx.date.month}/${tx.date.year}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '- ${formatPkr(tx.amount)}',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.red.shade700,
                                          fontSize: 14),
                                    ),
                                    if (canManage)
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline,
                                            color: Colors.red),
                                        tooltip: 'Delete entry',
                                        onPressed: () =>
                                            _confirmDeleteEntry(context, tx),
                                      ),
                                  ],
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
      },
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 4),
        Text(label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
      ],
    );
  }
}
