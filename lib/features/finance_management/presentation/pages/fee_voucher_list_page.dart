import 'dart:async';

import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'package:faiz_ul_kitab/core/cache/offline_banner.dart';
import 'package:faiz_ul_kitab/core/cache/offline_cache.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/core/pagination/pagination.dart';
import 'package:faiz_ul_kitab/core/pagination/pagination_widgets.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/export/csv_export.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/utils/phone_utils.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/repositories/finance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_bloc.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_event.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_state.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_depth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/finance_math.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/payment_history_page.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_depth_widgets.dart';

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
      ),
      child: const FeeVoucherListView(),
    );
  }
}

class FeeVoucherListView extends StatefulWidget {
  const FeeVoucherListView({super.key});

  @override
  State<FeeVoucherListView> createState() => _FeeVoucherListViewState();
}

class _FeeVoucherListViewState extends State<FeeVoucherListView> {
  String _searchQuery = '';

  // Phase 7: server-side pagination + offline read cache. Vouchers are
  // fetched page by page (.range); search is server-side across all
  // vouchers. Create/delete still go through FinanceBloc, whose
  // overview reload then triggers a first-page refresh here.
  static const int _pageSize = kDefaultPageSize;
  final OfflineCache _cache = OfflineCache();
  List<FeeVoucher> _vouchers = const [];
  PageRequest _request = const PageRequest(pageSize: _pageSize);
  bool _hasMore = false;
  int? _totalMatching;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  DateTime? _offlineSavedAt;
  DateTime? _lastUpdatedAt;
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

  Future<PageResult<FeeVoucher>> _fetchPage(PageRequest request,
      {required int alreadyLoaded}) async {
    var query = resolveSupabaseClient(null).from('fee_vouchers').select();
    final term = sanitizeSearchTerm(_searchQuery);
    if (term.isNotEmpty) {
      query = query.or(orIlikeCondition(
        const ['student_name', 'roll_number', 'month', 'status'],
        term,
      ));
    }
    final response = await query
        .order('due_date', ascending: false)
        .order('student_name', ascending: true)
        .range(request.from, request.to)
        .count(CountOption.exact);
    final vouchers = (response.data as List)
        .map((item) =>
            FeeVoucherModel.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
    return PageResult<FeeVoucher>(
      items: vouchers,
      request: request,
      totalCount: response.count,
      loadedCount: alreadyLoaded + vouchers.length,
    );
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
      if (!mounted || seq != _fetchSeq) return;
      setState(() {
        _vouchers = result.items;
        _request = request;
        _hasMore = result.hasMore;
        _totalMatching = result.totalCount;
        _loading = false;
        _offlineSavedAt = null;
        _lastUpdatedAt = DateTime.now();
      });
      if (_searchQuery.trim().isEmpty) {
        unawaited(_cache.save(OfflineCacheKeys.feeVoucherListFirstPage, {
          'vouchers': [
            for (final v in result.items)
              FeeVoucherModel(
                id: v.id,
                studentId: v.studentId,
                studentName: v.studentName,
                rollNumber: v.rollNumber,
                month: v.month,
                totalAmount: v.totalAmount,
                paidAmount: v.paidAmount,
                status: v.status,
                dueDate: v.dueDate,
                paymentDate: v.paymentDate,
                discountAmount: v.discountAmount,
                discountReason: v.discountReason,
                lateFineAmount: v.lateFineAmount,
                lateFineReason: v.lateFineReason,
                classId: v.classId,
              ).toJson(),
          ],
          'totalMatching': result.totalCount,
        }));
      }
    } catch (e) {
      if (!mounted || seq != _fetchSeq) return;
      if (_searchQuery.trim().isEmpty) {
        final entry =
            await _cache.read(OfflineCacheKeys.feeVoucherListFirstPage);
        final payload = entry?.payload;
        if (entry != null && payload is Map && mounted && seq == _fetchSeq) {
          final cached = (payload['vouchers'] as List? ?? const [])
              .map((item) => FeeVoucherModel.fromJson(
                  Map<String, dynamic>.from(item as Map)))
              .toList();
          setState(() {
            _vouchers = cached;
            _hasMore = false;
            _totalMatching =
                (payload['totalMatching'] as num?)?.toInt() ?? cached.length;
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
        if (_vouchers.isEmpty) {
          _error = friendlyErrorMessage(e, action: 'load fee vouchers');
        }
      });
      if (_vouchers.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'load fee vouchers')),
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
      final result = await _fetchPage(next, alreadyLoaded: _vouchers.length);
      if (!mounted || seq != _fetchSeq) return;
      setState(() {
        _vouchers = [..._vouchers, ...result.items];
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
        content: Text(friendlyErrorMessage(e, action: 'load more vouchers')),
        backgroundColor: Colors.red,
      ));
    }
  }

  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  void _showNewVoucherDialog(BuildContext context) {
    final bloc = context.read<FinanceBloc>();
    final now = DateTime.now();
    final nameController = TextEditingController();
    final rollController = TextEditingController();
    final monthController = TextEditingController(
        text: '${_monthNames[now.month - 1]} ${now.year}');
    final amountController = TextEditingController();
    final dueDateController = TextEditingController(
        text: _dateOnly(now.add(const Duration(days: 10))));
    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('New Voucher / نیا واؤچر'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Student Name'),
                  validator: (val) =>
                      requiredFieldValidator(val, label: 'Student name'),
                ),
                TextFormField(
                  controller: rollController,
                  decoration: const InputDecoration(labelText: 'Roll Number'),
                  validator: (val) =>
                      requiredFieldValidator(val, label: 'Roll number'),
                ),
                TextFormField(
                  controller: monthController,
                  decoration: const InputDecoration(labelText: 'Month'),
                  validator: (val) =>
                      requiredFieldValidator(val, label: 'Month'),
                ),
                TextFormField(
                  controller: amountController,
                  decoration:
                      const InputDecoration(labelText: 'Total Amount (PKR)'),
                  keyboardType: TextInputType.number,
                  validator: (val) => positiveAmountValidator(val),
                ),
                TextFormField(
                  controller: dueDateController,
                  decoration:
                      const InputDecoration(labelText: 'Due Date (yyyy-MM-dd)'),
                  validator: (val) =>
                      DateTime.tryParse(val?.trim() ?? '') == null
                          ? 'Please enter date as yyyy-MM-dd'
                          : null,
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
              bloc.add(CreateFeeVoucherEvent(FeeVoucher(
                id: '',
                studentId: '',
                studentName: nameController.text.trim(),
                rollNumber: rollController.text.trim(),
                month: monthController.text.trim(),
                totalAmount: double.parse(amountController.text.trim()),
                paidAmount: 0,
                status: FeeStatus.pending,
                dueDate: DateTime.parse(dueDateController.text.trim()),
              )));
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteVoucher(BuildContext context, FeeVoucher voucher) {
    final bloc = context.read<FinanceBloc>();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Voucher?'),
        content: Text(
            'Delete the ${voucher.month} voucher for ${voucher.studentName} '
            '(${voucher.rollNumber})? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              bloc.add(DeleteFeeVoucherEvent(voucher.id));
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  /// Phase 5: WhatsApp click-to-chat fee reminder. The voucher itself
  /// has no phone number, so the guardian phone is fetched from the
  /// student record (by student id, falling back to roll number), the
  /// number is normalized to 923xx…, and wa.me opens with an Urdu
  /// message naming the student, month and amount due.
  Future<void> _sendWhatsAppReminder(
      BuildContext context, FeeVoucher voucher) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final studentDataSource = StudentRemoteDataSourceImpl();
      StudentModel? student;
      if (voucher.studentId.trim().isNotEmpty) {
        student =
            await studentDataSource.getStudentById(voucher.studentId.trim());
      }
      student ??=
          await studentDataSource.getStudentById(voucher.rollNumber.trim());

      final uri = buildWhatsAppUri(
        phone: student?.guardianPhone,
        message: feeReminderMessage(
          studentName: voucher.studentName,
          month: voucher.month,
          amountDue: voucher.remainingAmount,
        ),
      );
      if (uri == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'سرپرست کا درست موبائل نمبر موجود نہیں ہے۔ '
              'Guardian mobile number is missing or invalid for this student.',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'واٹس ایپ نہیں کھل سکا۔ WhatsApp could not be opened.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
              friendlyErrorMessage(e, action: 'open the WhatsApp reminder')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Phase 6b: manual discount on one voucher (reason required).
  Future<void> _showDiscountDialog(
      BuildContext context, FeeVoucher voucher) async {
    final formKey = GlobalKey<FormState>();
    final amountController =
        TextEditingController(text: amountText(voucher.discountAmount));
    final reasonController =
        TextEditingController(text: voucher.discountReason ?? '');
    final maxDiscount = maxManualDiscount(voucher);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Manual Discount / دستی رعایت'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${voucher.studentName} (${voucher.rollNumber}) — '
                '${voucher.month}\n'
                'Total ${formatPkr(voucher.totalAmount)}'
                '${voucher.hasLateFine ? ' + fine ${formatPkr(voucher.lateFineAmount)}' : ''}'
                ', paid ${formatPkr(voucher.paidAmount)}. '
                'Max discount ${formatPkr(maxDiscount)}.',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              TextFormField(
                controller: amountController,
                decoration: const InputDecoration(
                    labelText: 'Discount amount (PKR) / رعایت کی رقم'),
                keyboardType: TextInputType.number,
                validator: (value) {
                  final parsed = parseAmount(value ?? '');
                  if (parsed == null || parsed < 0) {
                    return 'Enter a valid amount / درست رقم درج کریں';
                  }
                  if (parsed > maxDiscount) {
                    return 'Max discount is ${formatPkr(maxDiscount)}';
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: reasonController,
                decoration: const InputDecoration(labelText: 'Reason / وجہ'),
                validator: (value) =>
                    requiredFieldValidator(value, label: 'Reason'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (!(formKey.currentState?.validate() ?? false)) return;
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Save / محفوظ کریں'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await FinanceDepthRemoteDataSource().applyManualDiscount(
        voucher: voucher,
        discountAmount: parseAmount(amountController.text) ?? 0,
        reason: reasonController.text,
      );
      if (!context.mounted) return;
      showSuccessSnackBar(context, 'Discount saved. / رعایت محفوظ ہو گئی۔');
      _loadFirstPage();
    } catch (e) {
      if (context.mounted) {
        showErrorSnackBar(context, e, action: 'save discount');
      }
    }
  }

  Future<void> _openPaymentHistory(
      BuildContext context, FeeVoucher voucher) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaymentHistoryPage(
          voucherId: voucher.id,
          titleSuffix: '${voucher.studentName} ${voucher.month}',
        ),
      ),
    );
    if (mounted) _loadFirstPage();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Row visibility is enforced by Supabase RLS; the UI only gates the
    // create/delete actions by role.
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        final role =
            authState is AuthenticatedState ? authState.user.role : null;
        final canManage = role == UserRole.admin ||
            role == UserRole.principal ||
            role == UserRole.accountant;

        return Scaffold(
          appBar: AppBar(
            title: Text(context.tr('fee_vouchers')),
            actions: [
              PopupMenuButton<String>(
                icon: const Icon(Icons.file_download_rounded),
                tooltip: 'Export CSV',
                onSelected: (value) {
                  final vouchers = _vouchers;
                  final duesOnly = value == 'dues';
                  final exported = duesOnly
                      ? vouchers.where((v) => v.remainingAmount > 0).toList()
                      : vouchers;
                  exportCsvWithFeedback(
                    context,
                    filename: exportCsvFilename(
                        duesOnly ? 'fee_dues' : 'fee_vouchers'),
                    content: feeVouchersToCsv(vouchers, duesOnly: duesOnly),
                    rowCount: exported.length,
                  );
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'all',
                    child: Text('Export loaded vouchers (CSV) / '
                        'دکھائے گئے واؤچرز'),
                  ),
                  PopupMenuItem(
                    value: 'dues',
                    child: Text('Export loaded dues only (CSV) / '
                        'دکھائے گئے بقایا جات'),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Refresh / تروتازہ کریں',
                onPressed: _loadFirstPage,
              ),
            ],
          ),
          floatingActionButton: canManage
              ? FloatingActionButton.extended(
                  onPressed: () => _showNewVoucherDialog(context),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New Voucher'),
                )
              : null,
          body: BlocListener<FinanceBloc, FinanceState>(
            // Create/delete run through the bloc; its overview reload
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
                if (_loading && _vouchers.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (_error != null && _vouchers.isEmpty) {
                  return AppErrorWidget(
                    message: _error!,
                    onRetry: _loadFirstPage,
                  );
                }
                // Search already applied server-side.
                final vouchers = _vouchers;
                if (vouchers.isEmpty && _searchQuery.trim().isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.receipt_long_rounded,
                              size: 64, color: Colors.grey.shade400),
                          const SizedBox(height: 16),
                          Text(
                            'No Fee Vouchers Found / کوئی واؤچر موجود نہیں',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No vouchers have been generated for this academic period.',
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: Colors.grey.shade600),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    if (_offlineSavedAt != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: OfflineBanner(
                          savedAt: _offlineSavedAt,
                          onRetry: _loadFirstPage,
                        ),
                      )
                    else if (_lastUpdatedAt != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: LastUpdatedLabel(savedAt: _lastUpdatedAt!),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText:
                              'Search by name, roll number, month or status / تلاش کریں',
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
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'تلاش تمام واؤچرز میں ہوتی ہے؛ فہرست $_pageSize، '
                          '$_pageSize کر کے لوڈ ہوتی ہے۔ Search covers '
                          'all vouchers; the list loads $_pageSize at '
                          'a time.',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: Colors.grey.shade600),
                        ),
                      ),
                    ),
                    if (vouchers.isEmpty)
                      const Expanded(
                        child: Center(
                          child: Text(
                            'No vouchers match your search / تلاش سے کوئی واؤچر نہیں ملا',
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16.0),
                          itemCount: vouchers.length + 1,
                          itemBuilder: (context, index) {
                            if (index == vouchers.length) {
                              return LoadMoreFooter(
                                hasMore: _hasMore && _offlineSavedAt == null,
                                isLoadingMore: _loadingMore,
                                loadedCount: vouchers.length,
                                totalCount: _totalMatching,
                                onLoadMore: _loadMore,
                              );
                            }
                            final v = vouchers[index];
                            final isPaid = v.status == FeeStatus.paid;
                            final isPartial = v.status == FeeStatus.partial;

                            return Card(
                              elevation: 1.5,
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                v.studentName,
                                                style: theme
                                                    .textTheme.titleMedium
                                                    ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.bold),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'Roll No: ${v.rollNumber} • ${v.month}',
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                        color: Colors
                                                            .grey.shade600),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: isPaid
                                                ? Colors.green.shade100
                                                : (isPartial
                                                    ? Colors.amber.shade100
                                                    : Colors.red.shade100),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            v.status.name.toUpperCase(),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: isPaid
                                                  ? Colors.green.shade900
                                                  : (isPartial
                                                      ? Colors.amber.shade900
                                                      : Colors.red.shade900),
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        if (canManage)
                                          IconButton(
                                            icon: const Icon(
                                                Icons.delete_outline,
                                                color: Colors.red),
                                            tooltip: 'Delete voucher',
                                            onPressed: () =>
                                                _confirmDeleteVoucher(
                                                    context, v),
                                          ),
                                      ],
                                    ),
                                    const Divider(height: 20),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text('Total Amount',
                                                style: TextStyle(
                                                    color: Colors.grey.shade600,
                                                    fontSize: 11)),
                                            Text(
                                              formatPkr(v.totalAmount),
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14),
                                            ),
                                          ],
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text('Paid Amount',
                                                style: TextStyle(
                                                    color: Colors.grey.shade600,
                                                    fontSize: 11)),
                                            Text(
                                              formatPkr(v.paidAmount),
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: Colors.green.shade800,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text('Due / Balance',
                                                style: TextStyle(
                                                    color: Colors.grey.shade600,
                                                    fontSize: 11)),
                                            Text(
                                              formatPkr(v.remainingAmount),
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: v.remainingAmount > 0
                                                    ? Colors.red.shade800
                                                    : Colors.grey.shade700,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (canManage && v.remainingAmount > 0)
                                          IconButton(
                                            icon: const Icon(Icons.chat_rounded,
                                                color: Color(0xFF25D366)),
                                            tooltip:
                                                'WhatsApp fee reminder / واٹس ایپ یاددہانی',
                                            onPressed: () =>
                                                _sendWhatsAppReminder(
                                                    context, v),
                                          ),
                                        PrintShareMenu(
                                          tooltip: 'Print / share receipt',
                                          onPrint: () =>
                                              printFeeReceipt(context, v),
                                          onShare: () =>
                                              shareFeeReceipt(context, v),
                                        ),
                                      ],
                                    ),
                                    if (v.hasDiscount || v.hasLateFine)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(
                                          [
                                            if (v.hasDiscount)
                                              'Discount: -${formatPkr(v.discountAmount)}'
                                                  '${v.discountReason == null || v.discountReason!.isEmpty ? '' : ' (${v.discountReason})'}',
                                            if (v.hasLateFine)
                                              'Late fine: +${formatPkr(v.lateFineAmount)}',
                                            'Payable: ${formatPkr(v.payableAmount)}',
                                          ].join(' • '),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                      ),
                                    if (canManage)
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          TextButton.icon(
                                            icon: const Icon(
                                                Icons.history_rounded,
                                                size: 18),
                                            label: const Text('Payments'),
                                            onPressed: () =>
                                                _openPaymentHistory(context, v),
                                          ),
                                          TextButton.icon(
                                            icon: const Icon(
                                                Icons.percent_rounded,
                                                size: 18),
                                            label: const Text('Discount'),
                                            onPressed: () =>
                                                _showDiscountDialog(context, v),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}
