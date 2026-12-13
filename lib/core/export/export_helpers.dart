import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import 'package:faiz_ul_kitab/core/export/csv_export.dart';
import 'package:faiz_ul_kitab/core/export/donation_receipt_pdf.dart';
import 'package:faiz_ul_kitab/core/export/fee_receipt_pdf.dart';
import 'package:faiz_ul_kitab/core/export/payslip_pdf.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/payroll_management/domain/entities/payroll.dart';
import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/core/export/report_card_pdf.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Print/share plumbing and one-call UI actions for Phase 3 exports, so
/// pages only need a single line per entry point. Every action reports
/// failures with a SnackBar instead of throwing into the widget tree.

/// Opens the platform print dialog for [bytes] (named [name]).
Future<void> printPdf(Uint8List bytes, String name) {
  return Printing.layoutPdf(
    onLayout: (_) async => bytes,
    name: name,
  );
}

/// Shares [bytes] as a PDF file through the platform share sheet.
Future<void> sharePdf(Uint8List bytes, String filename) {
  return Printing.sharePdf(bytes: bytes, filename: filename);
}

/// Institution settings for PDF letterheads. Never throws: on any error
/// (offline, no row, empty name) it falls back to the honest defaults so
/// printing is never blocked by a settings lookup.
Future<InstitutionSettings> loadInstitutionSettingsForExport() async {
  try {
    final settings = await SettingsRemoteDataSourceImpl().getSettings();
    if (settings.institutionName.trim().isEmpty) {
      return settings.copyWith(
          institutionName: defaultInstitutionSettings.institutionName);
    }
    return settings;
  } catch (_) {
    return defaultInstitutionSettings;
  }
}

void _showExportError(BuildContext context, Object error) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('Export failed: $error'),
      backgroundColor: Colors.red,
    ),
  );
}

/// Builds the receipt for [voucher] and opens the print dialog.
Future<void> printFeeReceipt(BuildContext context, FeeVoucher voucher) async {
  try {
    final institution = await loadInstitutionSettingsForExport();
    final bytes = await buildFeeReceiptPdf(voucher, institution);
    await printPdf(bytes, 'Fee Receipt ${shortReceiptNumber(voucher.id)}');
  } catch (e) {
    if (context.mounted) _showExportError(context, e);
  }
}

/// Builds the receipt for [voucher] and opens the share sheet.
Future<void> shareFeeReceipt(BuildContext context, FeeVoucher voucher) async {
  try {
    final institution = await loadInstitutionSettingsForExport();
    final bytes = await buildFeeReceiptPdf(voucher, institution);
    await sharePdf(bytes,
        'fee_receipt_${sanitizePdfText(voucher.rollNumber, fallback: 'student')}.pdf');
  } catch (e) {
    if (context.mounted) _showExportError(context, e);
  }
}

/// Builds the payslip for [payslip] and opens the print dialog.
Future<void> printPayslip(
    BuildContext context, Payslip payslip, String month) async {
  try {
    final institution = await loadInstitutionSettingsForExport();
    final bytes = await buildPayslipPdf(payslip, month, institution);
    await printPdf(bytes, 'Payslip $month ${payslip.teacherName}');
  } catch (e) {
    if (context.mounted) _showExportError(context, e);
  }
}

/// Builds the payslip for [payslip] and opens the share sheet.
Future<void> sharePayslip(
    BuildContext context, Payslip payslip, String month) async {
  try {
    final institution = await loadInstitutionSettingsForExport();
    final bytes = await buildPayslipPdf(payslip, month, institution);
    await sharePdf(bytes,
        'payslip_${sanitizePdfText(payslip.employeeId, fallback: 'teacher')}.pdf');
  } catch (e) {
    if (context.mounted) _showExportError(context, e);
  }
}

/// Builds the donation receipt and opens the print dialog.
Future<void> printDonationReceipt(
    BuildContext context, Donation donation) async {
  try {
    final institution = await loadInstitutionSettingsForExport();
    final bytes = await buildDonationReceiptPdf(donation, institution);
    await printPdf(
        bytes, 'Donation Receipt ${shortReceiptNumber(donation.id)}');
  } catch (e) {
    if (context.mounted) _showExportError(context, e);
  }
}

/// Builds the donation receipt and opens the share sheet.
Future<void> shareDonationReceipt(
    BuildContext context, Donation donation) async {
  try {
    final institution = await loadInstitutionSettingsForExport();
    final bytes = await buildDonationReceiptPdf(donation, institution);
    await sharePdf(
        bytes, 'donation_receipt_${shortReceiptNumber(donation.id)}.pdf');
  } catch (e) {
    if (context.mounted) _showExportError(context, e);
  }
}

/// Builds the report card for [student]/[results] and opens print.
Future<void> printReportCard(
  BuildContext context,
  ReportCardStudent student,
  List<ExamResultModel> results, {
  ReportCardExamInfo? examInfo,
}) async {
  try {
    final institution = await loadInstitutionSettingsForExport();
    final bytes = await buildReportCardPdf(student, results, institution,
        examInfo: examInfo);
    await printPdf(bytes, 'Report Card ${student.rollNumber}');
  } catch (e) {
    if (context.mounted) _showExportError(context, e);
  }
}

/// Builds the report card for [student]/[results] and opens share.
Future<void> shareReportCard(
  BuildContext context,
  ReportCardStudent student,
  List<ExamResultModel> results, {
  ReportCardExamInfo? examInfo,
}) async {
  try {
    final institution = await loadInstitutionSettingsForExport();
    final bytes = await buildReportCardPdf(student, results, institution,
        examInfo: examInfo);
    await sharePdf(bytes,
        'report_card_${sanitizePdfText(student.rollNumber, fallback: 'student')}.pdf');
  } catch (e) {
    if (context.mounted) _showExportError(context, e);
  }
}

/// Shares a CSV export, warning instead when there is nothing to export.
Future<void> exportCsvWithFeedback(
  BuildContext context, {
  required String filename,
  required String content,
  required int rowCount,
}) async {
  if (rowCount == 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Nothing to export yet.')),
    );
    return;
  }
  try {
    await shareCsv(filename, content);
  } catch (e) {
    if (context.mounted) _showExportError(context, e);
  }
}

/// Print/share popup menu used on voucher cards and result headers.
class PrintShareMenu extends StatelessWidget {
  final String tooltip;
  final VoidCallback onPrint;
  final VoidCallback onShare;

  const PrintShareMenu({
    super.key,
    required this.onPrint,
    required this.onShare,
    this.tooltip = 'Print / Share',
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.print_rounded),
      tooltip: tooltip,
      onSelected: (value) {
        if (value == 'print') {
          onPrint();
        } else if (value == 'share') {
          onShare();
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'print',
          child: ListTile(
            leading: Icon(Icons.print_rounded),
            title: Text('Print PDF'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: 'share',
          child: ListTile(
            leading: Icon(Icons.share_rounded),
            title: Text('Share PDF'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }
}

/// App-bar CSV export button (download icon) shared by list pages.
class CsvExportButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String tooltip;

  const CsvExportButton({
    super.key,
    required this.onPressed,
    this.tooltip = 'Export CSV',
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.file_download_rounded),
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }
}
