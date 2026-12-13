import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/utils/phone_utils.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_depth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/finance_math.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/widgets/finance_depth_widgets.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';

/// Phase 6b: dues ageing + defaulters. Buckets: current, 1-30,
/// 31-60, 60+ days overdue; per-student totals with WhatsApp
/// reminders; overdue vouchers show the suggested late fine (when
/// enabled) with apply/waive actions.
///
/// This screen works before phase6b SQL for ageing/WhatsApp (it only
/// needs fee_vouchers); fine actions then show the setup notice.
class DuesAgeingPage extends StatefulWidget {
  const DuesAgeingPage({super.key});

  @override
  State<DuesAgeingPage> createState() => _DuesAgeingPageState();
}

class _DuesAgeingPageState extends State<DuesAgeingPage> {
  final _depth = FinanceDepthRemoteDataSource();

  bool _loading = true;
  String? _error;
  List<FeeVoucher> _vouchers = const [];
  LateFineSettings _lateFine = const LateFineSettings();
  bool _lateFineSetupMissing = false;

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
      _vouchers = await FinanceRemoteDataSourceImpl().getFeeVouchers();
      try {
        _lateFine = await _depth.getLateFineSettings();
        _lateFineSetupMissing = false;
      } on Phase6bSetupException {
        _lateFine = const LateFineSettings();
        _lateFineSetupMissing = true;
      }
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _sendWhatsApp(StudentDues dues) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final studentDataSource = StudentRemoteDataSourceImpl();
      var student = dues.studentId.trim().isEmpty
          ? null
          : await studentDataSource.getStudentById(dues.studentId.trim());
      student ??=
          await studentDataSource.getStudentById(dues.rollNumber.trim());
      final months = dues.vouchers.map((v) => v.month).toSet().join(', ');
      final uri = buildWhatsAppUri(
        phone: student?.guardianPhone,
        message: feeReminderMessage(
          studentName: dues.studentName,
          month: months,
          amountDue: dues.totalDue,
        ),
      );
      if (uri == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'سرپرست کا درست موبائل نمبر موجود نہیں ہے۔ '
              'Guardian mobile number is missing or invalid.',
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
            content:
                Text('واٹس ایپ نہیں کھل سکا۔ WhatsApp could not be opened.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, e, action: 'open WhatsApp reminder');
      }
    }
  }

  Future<void> _applyFine(FeeVoucher voucher, double fine) async {
    final reason = await showReasonDialog(
      context,
      title: 'Apply Late Fine / جرمانہ لگائیں',
      label: 'Reason / وجہ',
      confirmText: 'Apply / لگائیں',
    );
    if (reason == null || !mounted) return;
    try {
      await _depth.applyLateFine(
        voucher: voucher,
        fineAmount: fine,
        reason: reason,
      );
      if (!mounted) return;
      showSuccessSnackBar(context, 'Late fine applied. / جرمانہ لگ گیا۔');
      await _load();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, action: 'apply late fine');
    }
  }

  Future<void> _waiveFine(FeeVoucher voucher) async {
    final reason = await showReasonDialog(
      context,
      title: 'Waive Late Fine / جرمانہ معاف کریں',
      confirmText: 'Waive / معاف کریں',
    );
    if (reason == null || !mounted) return;
    try {
      await _depth.waiveLateFine(voucher: voucher, reason: reason);
      if (!mounted) return;
      showSuccessSnackBar(context, 'Late fine waived. / جرمانہ معاف ہو گیا۔');
      await _load();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, action: 'waive late fine');
    }
  }

  Widget _bucketCard(AgeingBucket bucket, double total, Color color) {
    return Expanded(
      child: Card(
        color: color.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Text(
                bucket.label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(height: 4),
              Text(
                formatPkrCompact(total),
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: color, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _voucherTile(FeeVoucher voucher, bool canManage) {
    final today = DateTime.now();
    final overdue = daysOverdue(voucher, today);
    final fineDue = lateFineDue(
      voucher: voucher,
      settings: _lateFine,
      today: today,
    );
    final needsFine = fineNeedsApplying(
      voucher: voucher,
      settings: _lateFine,
      today: today,
    );
    return ListTile(
      dense: true,
      title: Text('${voucher.month} — ${formatPkr(voucher.remainingAmount)}'),
      subtitle: Text([
        'Due ${dateOnlyText(voucher.dueDate)}',
        if (overdue > 0) '$overdue days overdue',
        if (voucher.hasDiscount)
          'discount ${formatPkr(voucher.discountAmount)}',
        if (voucher.hasLateFine)
          'fine applied ${formatPkr(voucher.lateFineAmount)}',
        if (needsFine) 'fine due ${formatPkr(fineDue)}',
      ].join(' • ')),
      trailing: canManage && (needsFine || voucher.hasLateFine)
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (needsFine)
                  TextButton(
                    onPressed: () => _applyFine(voucher, fineDue),
                    child: const Text('Apply Fine'),
                  ),
                if (voucher.hasLateFine)
                  TextButton(
                    onPressed: () => _waiveFine(voucher),
                    child: const Text('Waive'),
                  ),
              ],
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canManage = canManageFinance(context);
    final ageing = buildDuesAgeing(_vouchers, DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dues & Defaulters / بقایا جات'),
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
          : _error != null
              ? AppErrorWidget(message: _error!, onRetry: _load)
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_lateFineSetupMissing) ...[
                        const Phase6bSetupBanner(),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          _bucketCard(
                            AgeingBucket.current,
                            ageing.totalsByBucket[AgeingBucket.current] ?? 0,
                            Colors.teal.shade700,
                          ),
                          _bucketCard(
                            AgeingBucket.days1To30,
                            ageing.totalsByBucket[AgeingBucket.days1To30] ?? 0,
                            Colors.amber.shade900,
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          _bucketCard(
                            AgeingBucket.days31To60,
                            ageing.totalsByBucket[AgeingBucket.days31To60] ?? 0,
                            Colors.orange.shade900,
                          ),
                          _bucketCard(
                            AgeingBucket.days60Plus,
                            ageing.totalsByBucket[AgeingBucket.days60Plus] ?? 0,
                            Colors.red.shade800,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Total dues: ${formatPkr(ageing.grandTotal)} • '
                        '${ageing.students.length} students',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),
                      if (ageing.students.isEmpty)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No outstanding dues. / کوئی بقایا نہیں۔ 🎉',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      else
                        for (final dues in ageing.students)
                          Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ExpansionTile(
                              leading: const Icon(Icons.person_rounded),
                              title: Text(
                                '${dues.studentName} (${dues.rollNumber})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                '${formatPkr(dues.totalDue)} • '
                                '${dues.vouchers.length} voucher(s)'
                                '${dues.oldestOverdueDays(DateTime.now()) > 0 ? ' • oldest ${dues.oldestOverdueDays(DateTime.now())} days overdue' : ''}',
                              ),
                              trailing: canManage
                                  ? IconButton(
                                      icon: const Icon(Icons.chat_rounded,
                                          color: Color(0xFF25D366)),
                                      tooltip: 'WhatsApp reminder',
                                      onPressed: () => _sendWhatsApp(dues),
                                    )
                                  : null,
                              children: [
                                for (final voucher in dues.vouchers)
                                  _voucherTile(voucher, canManage),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
    );
  }
}
