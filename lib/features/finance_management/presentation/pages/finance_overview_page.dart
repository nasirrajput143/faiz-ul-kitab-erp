import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/repositories/finance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_bloc.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_event.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_state.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_summary_card_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_depth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_depth_widgets.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';

class FinanceOverviewPage extends StatelessWidget {
  const FinanceOverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => FinanceBloc(
        repository: FinanceRepositoryImpl(
          localDataSource: FinanceLocalDataSourceImpl(),
          remoteDataSource: FinanceRemoteDataSourceImpl(),
        ),
      )..add(LoadFinanceOverview()),
      child: const FinanceOverviewView(),
    );
  }
}

class FinanceOverviewView extends StatefulWidget {
  const FinanceOverviewView({super.key});

  @override
  State<FinanceOverviewView> createState() => _FinanceOverviewViewState();
}

class _FinanceOverviewViewState extends State<FinanceOverviewView> {
  FinanceOverviewExtras? _extras;

  @override
  void initState() {
    super.initState();
    _loadExtras();
  }

  /// Phase 6b extras (fund balances + derived payroll expense).
  /// Failure only hides this section; the existing overview is
  /// unaffected, and missing phase6b tables show the setup banner.
  Future<void> _loadExtras() async {
    try {
      final extras = await FinanceDepthRemoteDataSource().getOverviewExtras();
      if (mounted) setState(() => _extras = extras);
    } catch (_) {
      if (mounted) {
        setState(
            () => _extras = const FinanceOverviewExtras(setupMissing: true));
      }
    }
  }

  Widget _buildExtrasSection(
      BuildContext context, double collected, double expenses) {
    final theme = Theme.of(context);
    final extras = _extras;
    if (extras == null) return const SizedBox.shrink();
    if (extras.setupMissing) {
      return const Column(
        children: [
          SizedBox(height: 24),
          Phase6bSetupBanner(),
        ],
      );
    }
    final netAfterPayroll = collected - expenses - extras.payrollPaidTotal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Text(
          'Donation Funds & Payroll / عطیات فنڈز و تنخواہیں',
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 1.5,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final fund in extras.funds)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${fund.name} (${fund.type.label})'),
                        Text(
                          formatPkr(fund.balance),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total donations (separate from income)'),
                    Text(
                      formatPkr(extras.donationsTotal),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Payroll paid (from payslips)'),
                    Text(
                      '- ${formatPkr(extras.payrollPaidTotal)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red.shade800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Net after payroll'),
                    Text(
                      formatPkr(netAfterPayroll),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Donations never count into fee income/net. Payroll '
                  'paid is derived from paid payslips — do not also '
                  'enter salary as a ledger expense.',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Finance & Accounts / مالیات و کھاتہ جات'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: () {
              context.read<FinanceBloc>().add(LoadFinanceOverview());
              _loadExtras();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          context.pushNamed(RouteNames.collectFee);
        },
        icon: const Icon(Icons.payments_rounded),
        label: const Text('Collect Fee / فیس وصول کریں'),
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
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Professional Finance Hero Header
                  const PortalHeroHeader(
                    title: 'Financial Management & Accounts',
                    subtitle:
                        'Institutional Ledger • Collections & Accounts Suite',
                    roleBadge: 'ACCOUNTANT / خزانچی',
                    icon: Icons.account_balance_rounded,
                  ),
                  const SizedBox(height: 24),

                  // 6-Tile Accountant Quick Action Matrix
                  Text(
                    'Finance Quick Actions / فوری مالیاتی سہولیات',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  PortalShortcutGrid(
                    items: [
                      ShortcutItem(
                        label: 'Collect Fee',
                        urduLabel: 'فیس وصولی',
                        icon: Icons.payments_rounded,
                        color: Colors.green.shade700,
                        onTap: () => context.pushNamed(RouteNames.collectFee),
                      ),
                      ShortcutItem(
                        label: 'Fee Vouchers',
                        urduLabel: 'واؤچرز فہرست',
                        icon: Icons.receipt_long_rounded,
                        color: Colors.amber.shade900,
                        onTap: () => context.pushNamed(RouteNames.feeVouchers),
                      ),
                      ShortcutItem(
                        label: 'Students List',
                        urduLabel: 'طلباء فیس ریکارڈ',
                        icon: Icons.people_alt_rounded,
                        color: AppColors.primary,
                        onTap: () => context.pushNamed(RouteNames.studentsList),
                      ),
                      ShortcutItem(
                        label: 'Financial Reports',
                        urduLabel: 'مالیاتی رپورٹس',
                        icon: Icons.analytics_rounded,
                        color: Colors.purple,
                        onTap: () =>
                            context.pushNamed(RouteNames.reportsOverview),
                      ),
                      ShortcutItem(
                        label: 'Expense Ledger',
                        urduLabel: 'اخراجات کھاتہ',
                        icon: Icons.account_balance_wallet_rounded,
                        color: Colors.red.shade700,
                        onTap: () =>
                            context.pushNamed(RouteNames.expenseLedger),
                      ),
                      ShortcutItem(
                        label: 'Notices',
                        urduLabel: 'اعلانات',
                        icon: Icons.campaign_rounded,
                        color: Colors.orange,
                        onTap: () => context.pushNamed(RouteNames.notices),
                      ),
                      ShortcutItem(
                        label: 'Fee Structures',
                        urduLabel: 'فیس اسٹرکچر',
                        icon: Icons.account_tree_rounded,
                        color: Colors.teal.shade700,
                        onTap: () =>
                            context.pushNamed(RouteNames.feeStructures),
                      ),
                      ShortcutItem(
                        label: 'Bulk Generate',
                        urduLabel: 'واؤچرز بنائیں',
                        icon: Icons.receipt_long_rounded,
                        color: Colors.indigo,
                        onTap: () =>
                            context.pushNamed(RouteNames.feeStructures),
                      ),
                      ShortcutItem(
                        label: 'Concessions',
                        urduLabel: 'رعایتیں',
                        icon: Icons.percent_rounded,
                        color: Colors.green.shade800,
                        onTap: () => context.pushNamed(RouteNames.concessions),
                      ),
                      ShortcutItem(
                        label: 'Dues & Defaulters',
                        urduLabel: 'بقایا جات',
                        icon: Icons.pending_actions_rounded,
                        color: Colors.red.shade800,
                        onTap: () => context.pushNamed(RouteNames.duesAgeing),
                      ),
                      ShortcutItem(
                        label: 'Payment History',
                        urduLabel: 'ادائیگی تاریخ',
                        icon: Icons.history_rounded,
                        color: Colors.blueGrey,
                        onTap: () =>
                            context.pushNamed(RouteNames.paymentHistory),
                      ),
                      ShortcutItem(
                        label: 'Donations',
                        urduLabel: 'عطیات',
                        icon: Icons.volunteer_activism_rounded,
                        color: Colors.teal.shade900,
                        onTap: () => context.pushNamed(RouteNames.donations),
                      ),
                      ShortcutItem(
                        label: 'Payroll',
                        urduLabel: 'تنخواہیں',
                        icon: Icons.payments_rounded,
                        color: Colors.deepPurple,
                        onTap: () => context.pushNamed(RouteNames.payroll),
                      ),
                      ShortcutItem(
                        label: 'Salary Profiles',
                        urduLabel: 'تنخواہ پروفائلز',
                        icon: Icons.badge_rounded,
                        color: Colors.brown,
                        onTap: () =>
                            context.pushNamed(RouteNames.salaryProfiles),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  Text(
                    'Financial Summary / مالیاتی خلاصہ',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth > 650;
                      return GridView.count(
                        crossAxisCount: isWide ? 4 : 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        childAspectRatio: isWide ? 1.5 : 1.3,
                        children: [
                          FinanceSummaryCardWidget(
                            title: 'Fee Collection',
                            amount: formatPkrCompact(state.totalCollected),
                            icon: Icons.account_balance_wallet_rounded,
                            color: Colors.green.shade700,
                          ),
                          FinanceSummaryCardWidget(
                            title: 'Outstanding Dues',
                            amount: formatPkrCompact(state.totalOutstanding),
                            icon: Icons.pending_actions_rounded,
                            color: Colors.red.shade700,
                          ),
                          FinanceSummaryCardWidget(
                            title: 'Monthly Expenses',
                            amount: formatPkrCompact(state.totalExpenses),
                            icon: Icons.receipt_long_rounded,
                            color: Colors.orange.shade800,
                          ),
                          FinanceSummaryCardWidget(
                            title: 'Net Balance',
                            amount: formatPkrCompact(
                                state.totalCollected - state.totalExpenses),
                            icon: Icons.trending_up_rounded,
                            color: primaryColor,
                          ),
                        ],
                      );
                    },
                  ),
                  _buildExtrasSection(
                      context, state.totalCollected, state.totalExpenses),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Recent Transactions / حالیہ لین دین',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.receipt_long_rounded, size: 18),
                        onPressed: () {
                          context.pushNamed(RouteNames.feeVouchers);
                        },
                        label: const Text('View All Vouchers'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 1.5,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    child: state.transactions.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Center(
                              child: Text(
                                'No recent transactions recorded.',
                                style: TextStyle(color: Colors.grey.shade600),
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: state.transactions.length,
                            separatorBuilder: (context, index) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final tx = state.transactions[index];
                              final isIncome =
                                  tx.type == TransactionType.income;
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: isIncome
                                      ? Colors.green.shade100
                                      : Colors.red.shade100,
                                  child: Icon(
                                    isIncome
                                        ? Icons.arrow_downward_rounded
                                        : Icons.arrow_upward_rounded,
                                    color: isIncome
                                        ? Colors.green.shade800
                                        : Colors.red.shade800,
                                    size: 20,
                                  ),
                                ),
                                title: Text(tx.title,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                            fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                    '${tx.category} • Ref: ${tx.referenceNumber}'),
                                trailing: Text(
                                  '${isIncome ? '+' : '-'} ${formatPkr(tx.amount)}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: isIncome
                                        ? Colors.green.shade800
                                        : Colors.red.shade800,
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }
}
