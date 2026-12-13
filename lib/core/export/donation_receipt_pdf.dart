import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Builds an A4 donation receipt PDF for [donation] with the
/// [institution] letterhead. Anonymous donors print as
/// 'Anonymous / گمنام' (Urdu via the bundled Amiri font).
Future<Uint8List> buildDonationReceiptPdf(
  Donation donation,
  InstitutionSettings institution,
) async {
  final fonts = await loadPdfFonts();
  final doc = pw.Document(
    title: 'Donation Receipt ${shortReceiptNumber(donation.id)}',
    author: sanitizePdfText(institution.institutionName,
        fallback: 'Faiz-ul-Kitab', allowArabic: false),
  );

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
              'DONATION RECEIPT',
              style: const pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 2,
                color: PdfColors.teal900,
              ),
            ),
          ),
          pw.SizedBox(height: 14),
          pdfLabelRow('Receipt No.', shortReceiptNumber(donation.id), fonts,
              boldValue: true),
          pdfLabelRow('Donor', donation.donorLabel, fonts, boldValue: true),
          pdfLabelRow('Fund', donation.fundName, fonts,
              fallback: 'General Fund'),
          pdfLabelRow('Date', formatPdfDate(donation.date), fonts),
          pdfLabelRow('Method', donation.method.label, fonts),
          if (donation.note.trim().isNotEmpty)
            pdfLabelRow('Note', donation.note, fonts),
          pw.SizedBox(height: 10),
          pw.Divider(color: PdfColors.grey400),
          pdfLabelRow('Amount Received', formatPdfMoney(donation.amount), fonts,
              boldValue: true),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 16),
          pw.Center(
            child: pw.Text(
              pdfDisplayText(fonts, 'جزاک اللہ خیرا'),
              style: pdfTextStyle(
                  fonts, pdfDisplayText(fonts, 'جزاک اللہ خیرا'),
                  fontSize: 14, bold: true, color: PdfColors.teal900),
            ),
          ),
          pw.SizedBox(height: 36),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pdfSignatureLine('Received By', fonts),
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
