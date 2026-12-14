import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'package:faiz_ul_kitab/core/cache/offline_banner.dart';
import 'package:faiz_ul_kitab/core/cache/offline_cache.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/core/pagination/pagination.dart';
import 'package:faiz_ul_kitab/core/pagination/pagination_widgets.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/financial_transaction_model.dart';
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
      ),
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

  // Phase 7: server-side pagination + offline read cache. Entries are
  // fetched page by page (.range, type = expense); search is
  // server-side over title/category/reference (amount/date text search
  // from the old client-side filter is not supported server-side).
  // Add/delete still go through FinanceBloc, whose overview reload
  // then triggers a first-page refresh here.
  static const int _pageSize = kDefaultPageSize;
  final OfflineCache _cache = OfflineCache();
  List<FinancialTransaction> _expenses = const [];
  PageRequest _request = const PageRequest(pageSize: _pageSize);
  bool _hasMore = false;
  int? _totalMatching;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  DateTime? _offlineSavedAt;
  DateTime? _lastUpdatedAt;
  double? _totalExpense;
  int? _expenseCount;
  Timer? _searchDebounce;
  int _fetchSeq = 0;

  @override
  void initState() {
    super.initState();
    _loadFirstPage();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<PageResult<FinancialTransaction>> _fetchPage(PageRequest request,
      {required int alreadyLoaded}) async {
    var query = resolveSupabaseClient(null)
        .from('financial_transactions')
        .select()
        .eq('type', 'expense');
    final term = sanitizeSearchTerm(_searchQuery);
    if (term.isNotEmpty) {
      query = query.or(orIlikeCondition(
        const ['title', 'category', 'reference_number'],
        term,
      ));
    }
    final response = await query
        .order('date', ascending: false)
        .order('title', ascending: true)
        .range(request.from, request.to)
        .count(CountOption.exact);
    final entries = (response.data as List)
        .map((item) => FinancialTransactionModel.fromJson(
            Map<String, dynamic>.from(item as Map)))
        .toList();
    return PageResult<FinancialTransaction>(
      items: entries,
      request: request,
      totalCount: response.count,
      loadedCount: alreadyLoaded + entries.length,
    );
  }

  /// Total outflow + entry count from an amount-only paged query
  /// (PostgREST aggregates are not assumed to be enabled).
  Future<void> _fetchSummary() async {
    final client = resolveSupabaseClient(null);
    var total = 0.0;
    var count = 0;
    var from = 0;
    while (true) {
      final data = await client
          .from('financial_transactions')
          .select('amount')
          .eq('type', 'expense')
          .range(from, from + 999);
      final rows = data as List;
      for (final row in rows) {
        total += ((row as Map)['amount'] as num?)?.toDouble() ?? 0;
        count++;
      }
      if (rows.length < 1000) break;
      from += 1000;
    }
    _totalExpense = total;
    _expenseCount = count;
  }

  Future<void> _loadFirstPage() async {
    final seq = ++_fetchSeq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      const request = PageRequest(pageSize: _pageSize);
      final result = await _fetchPage(request, alreadyLoaded: 0);
      await _fetchSummary();
      if (!mounted || seq != _fetchSeq) return;
      setState(() {
        _expenses = result.items;
        _request = request;
        _hasMore = result.hasMore;
        _totalMatching = result.totalCount;
        _loading = false;
        _offlineSavedAt = null;
        _lastUpdatedAt = DateTime.now();
      });
      if (_searchQuery.trim().isEmpty) {
        unawaited(_cache.save(OfflineCacheKeys.expenseLedgerFirstPage, {
          'expenses': [
            for (final t in result.items)
              FinancialTransactionModel(
                id: t.id,
                title: t.title,
                category: t.category,
                amount: t.amount,
                type: t.type,
                date: t.date,
                referenceNumber: t.referenceNumber,
              ).toJson(),
          ],
          'totalMatching': result.totalCount,
          'totalExpense': _totalExpense,
          'expenseCount': _expenseCount,
        }));
      }
    } catch (e) {
      if (!mounted || seq != _fetchSeq) return;
      if (_searchQuery.trim().isEmpty) {
        final entry =
            await _cache.read(OfflineCacheKeys.expenseLedgerFirstPage);
        final payload = entry?.payload;
        if (entry != null && payload is Map && mounted && seq == _fetchSeq) {
          final cached = (payload['expenses'] as List? ?? const [])
              .map((item) => FinancialTransactionModel.fromJson(
                  Map<String, dynamic>.from(item as Map)))
              .toList();
          setState(() {
            _expenses = cached;
            _hasMore = false;
            _totalMatching =
                (payload['totalMatching'] as num?)?.toInt() ?? cached.length;
            _totalExpense = (payload['totalExpense'] as num?)?.toDouble();
            _expenseCount = (payload['expenseCount'] as num?)?.toInt();
            _loading = false;
            _offlineSavedAt = entry.savedAt;
            _lastUpdatedAt = entry.savedAt;
          });
          return;
        }
      }
      if (!mounted || seq != _fetchSeq) return;
      setState(() {
        _loading = false;
        if (_expenses.isEmpty) {
          _error = friendlyErrorMessage(e, action: 'load the ledger');
        }
      });
      if (_expenses.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'load the ledger')),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _offlineSavedAt != null) return;
    final seq = _fetchSeq;
    setState(() => _loadingMore = true);
    try {
      final next = _request.next();
      final result = await _fetchPage(next, alreadyLoaded: _expenses.length);
      if (!mounted || seq != _fetchSeq) return;
      setState(() {
        _expenses = [..._expenses, ...result.items];
        _request = next;
        _hasMore = result.hasMore;
        _totalMatching = result.totalCount ?? _totalMatching;
        _loadingMore = false;
        _lastUpdatedAt = DateTime.now();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(friendlyErrorMessage(e, action: 'load more entries')),
        backgroundColor: Colors.red,
      ));
    }
  }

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
                onPressed: _loadFirstPage,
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
          body: BlocListener<FinanceBloc, FinanceState>(
            // Add/delete run through the bloc; its overview reload
            // (or an error) is our cue to refresh / report.
            listener: (context, state) {
              if (state is FinanceOverviewLoaded) {
                _loadFirstPage();
              } else if (state is FinanceError) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(state.message),
                  backgroundColor: Colors.red,
                ));
              }
            },
            child: Builder(
              builder: (context) {
                if (_loading && _expenses.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (_error != null && _expenses.isEmpty) {
                  return AppErrorWidget(
                    message: _error!,
                    onRetry: _loadFirstPage,
                  );
                }
                // Search already applied server-side; totals come from
                // the amount-only summary query.
                final expenses = _expenses;
                final totalExpense = _totalExpense ??
                    expenses.fold<double>(0, (sum, t) => sum + t.amount);
                final allExpenseCount = _expenseCount ?? expenses.length;

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_offlineSavedAt != null)
                        OfflineBanner(
                          savedAt: _offlineSavedAt,
                          onRetry: _loadFirstPage,
                        )
                      else if (_lastUpdatedAt != null) ...[
                        LastUpdatedLabel(savedAt: _lastUpdatedAt!),
                        const SizedBox(height: 8),
                      ],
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
                              _buildStatItem('Transactions', '$allExpenseCount',
                                  Colors.indigo),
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
                              'Search title, category or reference / تلاش کریں',
                          prefixIcon: Icon(Icons.search_rounded),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (value) {
                          setState(() => _searchQuery = value);
                          _searchDebounce?.cancel();
                          _searchDebounce = Timer(
                            const Duration(milliseconds: 400),
                            _loadFirstPage,
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'تلاش تمام اندراجات میں ہوتی ہے؛ فہرست $_pageSize، '
                        '$_pageSize کر کے لوڈ ہوتی ہے۔ Search covers all '
                        'entries; the list loads $_pageSize at a time.',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: Colors.grey.shade600),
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
                                  Text(allExpenseCount == 0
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
                      if (expenses.isNotEmpty)
                        LoadMoreFooter(
                          hasMore: _hasMore && _offlineSavedAt == null,
                          isLoadingMore: _loadingMore,
                          loadedCount: expenses.length,
                          totalCount: _totalMatching,
                          onLoadMore: _loadMore,
                        ),
                      const SizedBox(height: 32),
                    ],
                  ),
                );
              },
            ),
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
