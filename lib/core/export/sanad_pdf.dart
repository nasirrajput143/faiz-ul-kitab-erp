import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Phase 6c Hifz completion sanad (certificate) PDF: institution
/// header, student name (Urdu via Amiri), completion date, sanad
/// number, decorative double border and signature lines. A4
/// landscape, matching the other certificates.

class SanadData {
  final String studentName;
  final String fatherName;
  final String rollNumber;
  final DateTime completionDate;
  final String sanadNumber;

  const SanadData({
    required this.studentName,
    this.fatherName = '',
    this.rollNumber = '',
    required this.completionDate,
    this.sanadNumber = '',
  });
}

Future<Uint8List> buildSanadPdf(
  SanadData data,
  InstitutionSettings institution,
) async {
  final fonts = await loadPdfFonts();
  final doc = pw.Document(
    title: 'Hifz Sanad',
    author: sanitizePdfText(institution.institutionName,
        fallback: 'Faiz-ul-Kitab', allowArabic: false),
  );

  pw.Widget richText(String value,
      {double size = 13,
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.center,
      PdfColor? color}) {
    final display = pdfDisplayText(fonts, value, fallback: 'Student');
    return pw.Text(
      display,
      textAlign: align,
      style: pdfTextStyle(fonts, display,
          fontSize: size, bold: bold, color: color),
    );
  }

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => pw.Container(
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.teal900, width: 2.4),
        ),
        padding: const pw.EdgeInsets.all(6),
        child: pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.amber800, width: 1),
          ),
          padding: const pw.EdgeInsets.symmetric(horizontal: 36, vertical: 22),
          child: pw.Column(
            children: [
              institutionHeader(institution, fonts),
              pw.SizedBox(height: 8),
              richText('سندِ حفظ القرآن الکریم',
                  size: 20, bold: true, color: PdfColors.teal900),
              pw.Text(
                'SANAD - HIFZ-UL-QURAN COMPLETION',
                style: const pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 2,
                  color: PdfColors.teal900,
                ),
              ),
              pw.SizedBox(height: 14),
              richText(
                'This is to certify that',
                size: 12.5,
              ),
              pw.SizedBox(height: 6),
              richText(data.studentName, size: 24, bold: true),
              if (data.fatherName.trim().isNotEmpty)
                richText('Father: ${data.fatherName}', size: 12.5),
              pw.SizedBox(height: 10),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 30),
                child: richText(
                  'has successfully completed the memorisation (Hifz) '
                  'of the Holy Quran — all thirty paras — at this '
                  'institution. May Allah accept this effort and keep '
                  'the Quran preserved in his/her heart forever.',
                  size: 13,
                ),
              ),
              pw.SizedBox(height: 6),
              richText('جزاک اللہ خیراً', size: 14, bold: true),
              pw.Spacer(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      richText('Sanad No: ${data.sanadNumber}',
                          size: 10.5, align: pw.TextAlign.left),
                      richText(
                          'Completion Date: ${formatPdfDate(data.completionDate)}',
                          size: 10.5,
                          align: pw.TextAlign.left),
                      if (data.rollNumber.trim().isNotEmpty)
                        richText('Roll No: ${data.rollNumber}',
                            size: 10.5, align: pw.TextAlign.left),
                    ],
                  ),
                  pdfSignatureLine('Ustad / Teacher', fonts),
                  pdfSignatureLine('Principal', fonts),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  return doc.save();
}
