import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Builds an A4 fee receipt PDF for [voucher] with the [institution]
/// letterhead. Returns the raw PDF bytes for printing/sharing.
///
/// Urdu/Arabic-script names are drawn in the bundled Amiri font, shaped
/// by the reshaper in arabic_text.dart; Latin text uses Helvetica. See
/// pdf_common.dart.
Future<Uint8List> buildFeeReceiptPdf(
  FeeVoucher voucher,
  InstitutionSettings institution,
) async {
  final fonts = await loadPdfFonts();
  final doc = pw.Document(
    title: 'Fee Receipt ${shortReceiptNumber(voucher.id)}',
    // PDF metadata stays Latin-only.
    author: sanitizePdfText(institution.institutionName,
        fallback: 'Faiz-ul-Kitab', allowArabic: false),
  );

  final balance = voucher.remainingAmount;
  final statusLabel = switch (voucher.status) {
    FeeStatus.paid => 'PAID',
    FeeStatus.partial => 'PARTIAL',
    FeeStatus.pending => 'PENDING',
    FeeStatus.overdue => 'OVERDUE',
  };

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          institutionHeader(institution, fonts),
          pw.SizedBox(height: 14),
          pw.Center(
            child: pw.Text(
              'FEE RECEIPT',
              style: const pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 2,
                color: PdfColors.teal900,
              ),
            ),
          ),
          pw.SizedBox(height: 14),
          pdfLabelRow('Receipt No.', shortReceiptNumber(voucher.id), fonts,
              boldValue: true),
          pdfLabelRow('Student Name', voucher.studentName, fonts,
              boldValue: true, fallback: 'Student'),
          pdfLabelRow('Roll Number', voucher.rollNumber, fonts),
          pdfLabelRow('Fee Month', voucher.month, fonts),
          pdfLabelRow('Status', statusLabel, fonts, boldValue: true),
          pw.SizedBox(height: 10),
          pw.Divider(color: PdfColors.grey400),
          pdfLabelRow(
              'Total Amount', formatPdfMoney(voucher.totalAmount), fonts),
          // Phase 6b: discount / late fine lines only when present,
          // so old receipts print exactly as before.
          if (voucher.hasDiscount)
            pdfLabelRow(
              voucher.discountReason == null ||
                      voucher.discountReason!.trim().isEmpty
                  ? 'Discount'
                  : 'Discount (${voucher.discountReason!.trim()})',
              '- ${formatPdfMoney(voucher.discountAmount)}',
              fonts,
            ),
          if (voucher.hasLateFine)
            pdfLabelRow(
              'Late Fine',
              '+ ${formatPdfMoney(voucher.lateFineAmount)}',
              fonts,
            ),
          if (voucher.hasDiscount || voucher.hasLateFine)
            pdfLabelRow(
                'Payable Amount', formatPdfMoney(voucher.payableAmount), fonts,
                boldValue: true),
          pdfLabelRow('Paid Amount', formatPdfMoney(voucher.paidAmount), fonts),
          pdfLabelRow('Balance Due', formatPdfMoney(balance), fonts,
              boldValue: true),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 6),
          pdfLabelRow('Due Date', formatPdfDate(voucher.dueDate), fonts),
          pdfLabelRow(
              'Payment Date', formatPdfDate(voucher.paymentDate), fonts),
          pw.SizedBox(height: 36),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pdfSignatureLine('Received By / Accountant', fonts),
              pdfSignatureLine('Authorized Signature', fonts),
            ],
          ),
          pw.Spacer(),
          pw.Center(
            child: pw.Text(
              'This is a computer-generated receipt.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          ),
        ],
      ),
    ),
  );

  return doc.save();
}
