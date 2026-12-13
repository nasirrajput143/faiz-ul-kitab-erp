import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Builds an A4 fee receipt PDF for [voucher] with the [institution]
/// letterhead. Returns the raw PDF bytes for printing/sharing.
///
/// All text goes through [sanitizePdfText]: the built-in Helvetica font
/// cannot render Urdu/Arabic script, so such characters are stripped
/// (with a Latin fallback) rather than crashing. See pdf_common.dart.
Future<Uint8List> buildFeeReceiptPdf(
  FeeVoucher voucher,
  InstitutionSettings institution,
) async {
  final doc = pw.Document(
    title: 'Fee Receipt ${shortReceiptNumber(voucher.id)}',
    author:
        sanitizePdfText(institution.institutionName, fallback: 'Faiz-ul-Kitab'),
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
          institutionHeader(institution),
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
          pdfLabelRow('Receipt No.', shortReceiptNumber(voucher.id),
              boldValue: true),
          pdfLabelRow('Student Name',
              sanitizePdfText(voucher.studentName, fallback: 'Student'),
              boldValue: true),
          pdfLabelRow('Roll Number', sanitizePdfText(voucher.rollNumber)),
          pdfLabelRow('Fee Month', sanitizePdfText(voucher.month)),
          pdfLabelRow('Status', statusLabel, boldValue: true),
          pw.SizedBox(height: 10),
          pw.Divider(color: PdfColors.grey400),
          pdfLabelRow('Total Amount', formatPdfMoney(voucher.totalAmount)),
          pdfLabelRow('Paid Amount', formatPdfMoney(voucher.paidAmount)),
          pdfLabelRow('Balance Due', formatPdfMoney(balance), boldValue: true),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 6),
          pdfLabelRow('Due Date', formatPdfDate(voucher.dueDate)),
          pdfLabelRow('Payment Date', formatPdfDate(voucher.paymentDate)),
          pw.SizedBox(height: 36),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pdfSignatureLine('Received By / Accountant'),
              pdfSignatureLine('Authorized Signature'),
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
