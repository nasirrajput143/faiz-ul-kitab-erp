import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Phase 6c certificates: leaving, character and merit templates on
/// A4 landscape with institution header, decorative double border,
/// Urdu name support (Amiri) and signature lines. Fields are edited
/// in the app dialog before printing; no new SQL is needed.

enum CertificateType { leaving, character, merit }

extension CertificateTypeLabel on CertificateType {
  String get title => switch (this) {
        CertificateType.leaving => 'LEAVING CERTIFICATE',
        CertificateType.character => 'CHARACTER CERTIFICATE',
        CertificateType.merit => 'MERIT CERTIFICATE',
      };

  String get urduTitle => switch (this) {
        CertificateType.leaving => 'سندِ رخصت',
        CertificateType.character => 'سندِ حسنِ اخلاق',
        CertificateType.merit => 'سندِ امتیاز',
      };
}

class CertificateData {
  final CertificateType type;
  final String studentName;
  final String fatherName;
  final String rollNumber;
  final String className;
  final String certificateNumber;
  final DateTime issueDate;

  /// Leaving: admission + leaving dates. Merit: exam/position text.
  /// Character: conduct text. Free text edited in the dialog.
  final String bodyText;

  /// Optional extra detail lines (label -> value), e.g. Date of
  /// Birth, Admission Date, Position.
  final Map<String, String> details;

  const CertificateData({
    required this.type,
    required this.studentName,
    this.fatherName = '',
    this.rollNumber = '',
    this.className = '',
    this.certificateNumber = '',
    required this.issueDate,
    this.bodyText = '',
    this.details = const {},
  });
}

/// Default body wording per type; the dialog prefills this and staff
/// can edit before printing.
String defaultCertificateBody(CertificateType type, CertificateData data) {
  final name =
      data.studentName.trim().isEmpty ? 'the student' : data.studentName.trim();
  final father = data.fatherName.trim();
  final className = data.className.trim();
  switch (type) {
    case CertificateType.leaving:
      return 'This is to certify that $name'
          '${father.isNotEmpty ? ', son/daughter of $father,' : ''}'
          ' was a student of this institution'
          '${className.isNotEmpty ? ' in $className' : ''}'
          ' and has now left the institution. '
          'All dues have been cleared.';
    case CertificateType.character:
      return 'This is to certify that $name'
          '${father.isNotEmpty ? ', son/daughter of $father,' : ''}'
          '${className.isNotEmpty ? ' of $className,' : ''}'
          ' bears a good moral character. '
          'His/Her conduct during the stay at this institution '
          'remained satisfactory.';
    case CertificateType.merit:
      return 'This certificate is proudly presented to $name'
          '${father.isNotEmpty ? ', son/daughter of $father,' : ''}'
          '${className.isNotEmpty ? ' of $className,' : ''}'
          ' in recognition of outstanding academic achievement.';
  }
}

/// Auto certificate number suggestion, editable in the dialog:
/// `CERT-LEAVING-2026-FK-104`.
String suggestCertificateNumber({
  required CertificateType type,
  required String rollNumber,
  required DateTime issueDate,
}) {
  final cleaned = rollNumber
      .trim()
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return 'CERT-${type.name.toUpperCase()}-${issueDate.year}-'
      '${cleaned.isEmpty ? 'STUDENT' : cleaned}';
}

Future<Uint8List> buildCertificatePdf(
  CertificateData data,
  InstitutionSettings institution,
) async {
  final fonts = await loadPdfFonts();
  final doc = pw.Document(
    title: data.type.title,
    author: sanitizePdfText(institution.institutionName,
        fallback: 'Faiz-ul-Kitab', allowArabic: false),
  );

  pw.Widget richText(String value,
      {double size = 13,
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.center}) {
    final display = pdfDisplayText(fonts, value, fallback: 'Student');
    return pw.Text(
      display,
      textAlign: align,
      style: pdfTextStyle(fonts, display, fontSize: size, bold: bold),
    );
  }

  final body = data.bodyText.trim().isEmpty
      ? defaultCertificateBody(data.type, data)
      : data.bodyText.trim();

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => pw.Container(
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.teal900, width: 2.2),
        ),
        padding: const pw.EdgeInsets.all(6),
        child: pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.amber800, width: 0.9),
          ),
          padding: const pw.EdgeInsets.symmetric(horizontal: 36, vertical: 24),
          child: pw.Column(
            children: [
              institutionHeader(institution, fonts),
              pw.SizedBox(height: 10),
              pw.Text(
                data.type.title,
                style: const pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 2.5,
                  color: PdfColors.teal900,
                ),
              ),
              richText(data.type.urduTitle, size: 15, bold: true),
              pw.SizedBox(height: 14),
              richText(data.studentName, size: 22, bold: true),
              if (data.fatherName.trim().isNotEmpty)
                richText('Father: ${data.fatherName}', size: 12),
              pw.SizedBox(height: 12),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 24),
                child: richText(body, size: 13),
              ),
              if (data.details.isNotEmpty) ...[
                pw.SizedBox(height: 14),
                pw.Wrap(
                  spacing: 28,
                  runSpacing: 4,
                  alignment: pw.WrapAlignment.center,
                  children: [
                    for (final entry in data.details.entries)
                      if (entry.value.trim().isNotEmpty)
                        richText('${entry.key}: ${entry.value}', size: 11.5),
                  ],
                ),
              ],
              pw.Spacer(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      richText('Certificate No: ${data.certificateNumber}',
                          size: 10.5, align: pw.TextAlign.left),
                      richText('Date: ${formatPdfDate(data.issueDate)}',
                          size: 10.5, align: pw.TextAlign.left),
                      if (data.rollNumber.trim().isNotEmpty)
                        richText('Roll No: ${data.rollNumber}',
                            size: 10.5, align: pw.TextAlign.left),
                    ],
                  ),
                  pdfSignatureLine('Class Teacher', fonts),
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
