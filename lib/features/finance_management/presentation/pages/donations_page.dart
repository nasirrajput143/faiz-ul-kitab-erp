import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_depth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_depth_widgets.dart';

/// Phase 6b: donation funds (zakat/sadaqah/general/building/other)
/// with balances, add-donation flow and donation receipt PDFs.
/// Donations are not ledger income — balances are reported
/// separately (see supabase/README.md).
class DonationsPage extends StatefulWidget {
  const DonationsPage({super.key});

  @override
  State<DonationsPage> createState() => _DonationsPageState();
}

class _DonationsPageState extends State<DonationsPage> {
  final _depth = FinanceDepthRemoteDataSource();

  bool _loading = true;
  bool _setupMissing = false;
  String? _error;
  List<DonationFund> _funds = const [];
  List<Donation> _donations = const [];
  String? _fundFilterId;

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
      _funds = await _depth.getFundsWithBalances();
      _donations = await _depth.getDonations(fundId: _fundFilterId);
      _setupMissing = false;
    } on Phase6bSetupException {
      _funds = const [];
      _donations = const [];
      _setupMissing = true;
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addFund() async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    var type = FundType.general;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add Fund / نیا فنڈ'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(
                      labelText: 'Fund name / فنڈ کا نام'),
                  validator: (value) =>
                      requiredFieldValidator(value, label: 'Fund name'),
                ),
                DropdownButtonFormField<FundType>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Type / قسم'),
                  items: [
                    for (final t in FundType.values)
                      DropdownMenuItem(value: t, child: Text(t.label)),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => type = value ?? type),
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
              child: const Text('Add / شامل کریں'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _depth.addFund(name: nameController.text, type: type);
      if (!mounted) return;
      showSuccessSnackBar(context, 'Fund added. / فنڈ شامل ہو گیا۔');
      await _load();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, action: 'add fund');
    }
  }

  Future<void> _addDonation() async {
    final activeFunds = _funds.where((f) => f.isActive).toList();
    if (activeFunds.isEmpty) {
      showErrorSnackBar(context, 'No active funds. Add a fund first.');
      return;
    }
    final formKey = GlobalKey<FormState>();
    var fund = activeFunds.first;
    var method = PaymentMethod.cash;
    final donorController = TextEditingController();
    final amountController = TextEditingController();
    final dateController =
        TextEditingController(text: dateOnlyText(DateTime.now()));
    final noteController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add Donation / عطیہ شامل کریں'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: fund.id,
                    decoration: const InputDecoration(labelText: 'Fund / فنڈ'),
                    items: [
                      for (final f in activeFunds)
                        DropdownMenuItem(
                          value: f.id,
                          child: Text('${f.name} (${f.type.label})'),
                        ),
                    ],
                    onChanged: (value) => setDialogState(() {
                      fund = activeFunds.firstWhere((f) => f.id == value,
                          orElse: () => fund);
                    }),
                  ),
                  TextFormField(
                    controller: donorController,
                    decoration: const InputDecoration(
                      labelText: 'Donor name (blank = anonymous) / عطیہ دہندہ',
                    ),
                  ),
                  TextFormField(
                    controller: amountController,
                    decoration:
                        const InputDecoration(labelText: 'Amount (PKR) / رقم'),
                    keyboardType: TextInputType.number,
                    validator: (value) => positiveAmountValidator(value),
                  ),
                  DropdownButtonFormField<PaymentMethod>(
                    initialValue: method,
                    decoration:
                        const InputDecoration(labelText: 'Method / طریقہ'),
                    items: [
                      for (final m in PaymentMethod.values)
                        DropdownMenuItem(value: m, child: Text(m.label)),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => method = value ?? method),
                  ),
                  TextFormField(
                    controller: dateController,
                    decoration: const InputDecoration(
                        labelText: 'Date (yyyy-MM-dd) / تاریخ'),
                    validator: (value) =>
                        DateTime.tryParse(value?.trim() ?? '') == null
                            ? 'Please enter date as yyyy-MM-dd'
                            : null,
                  ),
                  TextFormField(
                    controller: noteController,
                    decoration: const InputDecoration(
                        labelText: 'Note / نوٹ (optional)'),
                  ),
                ],
              ),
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
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final donation = await _depth.addDonation(
        fund: fund,
        donorName: donorController.text,
        amount: parseAmount(amountController.text) ?? 0,
        date: DateTime.parse(dateController.text.trim()),
        method: method,
        note: noteController.text,
      );
      if (!mounted) return;
      showSuccessSnackBar(context, 'Donation recorded. / عطیہ درج ہو گیا۔');
      await _load();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Donation Receipt / عطیے کی رسید'),
          content: Text(
            '${donation.donorLabel}\n${donation.fundName}\n'
            '${formatPkr(donation.amount)}',
          ),
          actions: [
            TextButton.icon(
              onPressed: () => shareDonationReceipt(dialogContext, donation),
              icon: const Icon(Icons.share_rounded),
              label: const Text('Share'),
            ),
            TextButton.icon(
              onPressed: () => printDonationReceipt(dialogContext, donation),
              icon: const Icon(Icons.print_rounded),
              label: const Text('Print'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, action: 'add donation');
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = canManageFinance(context);
    final total = _funds.fold<double>(0, (sum, f) => sum + f.balance);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Donations / عطیات'),
        actions: [
          if (canManage && !_setupMissing)
            IconButton(
              icon: const Icon(Icons.create_new_folder_rounded),
              tooltip: 'Add fund',
              onPressed: _addFund,
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: canManage && !_setupMissing
          ? FloatingActionButton.extended(
              onPressed: _addDonation,
              icon: const Icon(Icons.volunteer_activism_rounded),
              label: const Text('Donation'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _setupMissing
              ? Phase6bSetupState(onRetry: _load)
              : _error != null
                  ? AppErrorWidget(message: _error!, onRetry: _load)
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Fund balances / فنڈ بیلنس — total '
                            '${formatPkr(total)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Donations are kept separate from fee income '
                            'and net balance.',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final fund in _funds)
                                SizedBox(
                                  width: 170,
                                  child: Card(
                                    color: _fundFilterId == fund.id
                                        ? Colors.teal.shade50
                                        : null,
                                    child: InkWell(
                                      onTap: () {
                                        setState(() {
                                          _fundFilterId =
                                              _fundFilterId == fund.id
                                                  ? null
                                                  : fund.id;
                                        });
                                        _load();
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              fund.name,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            Text(
                                              fund.type.label,
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              formatPkr(fund.balance),
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.teal.shade800,
                                              ),
                                            ),
                                            Text(
                                              '${fund.donationCount} donations'
                                              '${fund.isActive ? '' : ' • inactive'}',
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Text(
                            _fundFilterId == null
                                ? 'Recent donations / حالیہ عطیات'
                                : 'Donations in selected fund',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          if (_donations.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(
                                child: Text(
                                    'No donations yet. / ابھی کوئی عطیہ نہیں۔'),
                              ),
                            )
                          else
                            for (final donation in _donations)
                              Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: ListTile(
                                  leading: const Icon(
                                      Icons.volunteer_activism_rounded,
                                      color: Colors.teal),
                                  title: Text(
                                    '${donation.donorLabel} — '
                                    '${formatPkr(donation.amount)}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                  subtitle: Text([
                                    donation.fundName,
                                    dateOnlyText(donation.date),
                                    donation.method.label,
                                    if (donation.note.isNotEmpty) donation.note,
                                  ].join(' • ')),
                                  trailing: PrintShareMenu(
                                    tooltip: 'Donation receipt',
                                    onPrint: () =>
                                        printDonationReceipt(context, donation),
                                    onShare: () =>
                                        shareDonationReceipt(context, donation),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
    );
  }
}
