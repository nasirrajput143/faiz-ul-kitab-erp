import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_depth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_depth_widgets.dart';

/// Phase 6b: fee payment history (per voucher/student via search)
/// with admin-only reversal (reason required; the voucher balance
/// is recomputed and the payment stays visible as reversed).
class PaymentHistoryPage extends StatefulWidget {
  /// When set, only this voucher's payments are shown.
  final String? voucherId;
  final String? titleSuffix;

  const PaymentHistoryPage({super.key, this.voucherId, this.titleSuffix});

  @override
  State<PaymentHistoryPage> createState() => _PaymentHistoryPageState();
}

class _PaymentHistoryPageState extends State<PaymentHistoryPage> {
  final _depth = FinanceDepthRemoteDataSource();

  bool _loading = true;
  bool _setupMissing = false;
  String? _error;
  List<FeePayment> _payments = const [];
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _payments = await _depth.getPayments(voucherId: widget.voucherId);
      _setupMissing = false;
    } on Phase6bSetupException {
      _payments = const [];
      _setupMissing = true;
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _reverse(FeePayment payment) async {
    final reason = await showReasonDialog(
      context,
      title: 'Reverse Payment / ادائیگی واپس کریں',
      label: 'Reversal reason / واپسی کی وجہ',
      confirmText: 'Reverse / واپس کریں',
    );
    if (reason == null || !mounted) return;
    try {
      await _depth.reversePayment(payment: payment, reason: reason);
      if (!mounted) return;
      showSuccessSnackBar(context, 'Payment reversed. / ادائیگی واپس ہو گئی۔');
      await _load();
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, e, action: 'reverse the payment');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(context);
    final query = _search.trim().toLowerCase();
    final visible = query.isEmpty
        ? _payments
        : _payments
            .where((p) =>
                p.studentName.toLowerCase().contains(query) ||
                p.rollNumber.toLowerCase().contains(query) ||
                p.month.toLowerCase().contains(query) ||
                p.method.name.contains(query))
            .toList();
    final activeTotal = visible
        .where((p) => !p.isReversed)
        .fold<double>(0, (sum, p) => sum + p.amount);

    return Scaffold(
      appBar: AppBar(
        title: Text(
            'Payment History / ادائیگی تاریخ${widget.titleSuffix == null ? '' : ' — ${widget.titleSuffix}'}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _setupMissing
              ? Phase6bSetupState(onRetry: _load)
              : _error != null
                  ? AppErrorWidget(message: _error!, onRetry: _load)
                  : Column(
                      children: [
                        if (widget.voucherId == null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                            child: TextField(
                              decoration: const InputDecoration(
                                hintText:
                                    'Search student, roll, month / تلاش کریں',
                                prefixIcon: Icon(Icons.search_rounded),
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              onChanged: (value) =>
                                  setState(() => _search = value),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${visible.length} payments • '
                              'active total ${formatPkr(activeTotal)}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        Expanded(
                          child: visible.isEmpty
                              ? const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Text(
                                      'No payments recorded yet. / '
                                      'ابھی کوئی ادائیگی درج نہیں۔',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.all(16),
                                  itemCount: visible.length,
                                  itemBuilder: (itemContext, index) {
                                    final payment = visible[index];
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      child: ListTile(
                                        leading: Icon(
                                          payment.isReversed
                                              ? Icons.undo_rounded
                                              : Icons.payments_rounded,
                                          color: payment.isReversed
                                              ? Colors.red
                                              : Colors.green.shade700,
                                        ),
                                        title: Text(
                                          '${payment.studentName} '
                                          '(${payment.rollNumber}) — '
                                          '${formatPkr(payment.amount)}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            decoration: payment.isReversed
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                        ),
                                        subtitle: Text([
                                          payment.month,
                                          payment.method.label,
                                          if (payment.paidAt != null)
                                            dateOnlyText(payment.paidAt!),
                                          if (payment.isReversed)
                                            'REVERSED / واپس: '
                                                '${payment.reversalReason ?? ''}',
                                        ].join(' • ')),
                                        trailing: admin && !payment.isReversed
                                            ? IconButton(
                                                icon: const Icon(
                                                    Icons.undo_rounded,
                                                    color: Colors.red),
                                                tooltip:
                                                    'Reverse payment (admin)',
                                                onPressed: () =>
                                                    _reverse(payment),
                                              )
                                            : null,
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
    );
  }
}
