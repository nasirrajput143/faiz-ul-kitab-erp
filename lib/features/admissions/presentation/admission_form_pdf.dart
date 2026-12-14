import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/features/admissions/domain/admission_logic.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Phase 8C admission form PDF: the paper form for one application —
/// applicant details, desired class, pipeline status, the required
/// documents checklist to tick by hand, and signature lines. Urdu text
/// renders in the bundled Amiri font through pdf_common, exactly like
/// the fee receipt / report card exports.
Future<Uint8List> buildAdmissionFormPdf(
  AdmissionApplication application,
  InstitutionSettings institution, {
  String? rollNumber,
}) async {
  final fonts = await loadPdfFonts();
  final doc = pw.Document(
    title: 'Admission Form ${shortReceiptNumber(application.id)}',
    author: sanitizePdfText(institution.institutionName,
        fallback: 'Faiz-ul-Kitab', allowArabic: false),
  );

  final urduTitle = pdfDisplayText(fonts, 'داخلہ فارم');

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
              'ADMISSION FORM',
              style: const pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 2,
                color: PdfColors.teal900,
              ),
            ),
          ),
          pw.Center(
            child: pw.Text(
              urduTitle,
              style: pdfTextStyle(fonts, urduTitle,
                  fontSize: 14, bold: true, color: PdfColors.teal900),
            ),
          ),
          pw.SizedBox(height: 14),
          pdfLabelRow('Form No.', shortReceiptNumber(application.id), fonts,
              boldValue: true),
          pdfLabelRow(
            'Date',
            formatPdfDate(application.appliedAt ?? application.createdAt),
            fonts,
          ),
          pdfLabelRow(
              'Status', admissionStatusLabel(application.status), fonts),
          if (application.status == 'waitlisted' &&
              application.waitlistPosition != null)
            pdfLabelRow(
                'Waitlist Position', '${application.waitlistPosition}', fonts),
          pw.SizedBox(height: 8),
          pw.Divider(color: PdfColors.grey400),
          pdfLabelRow('Applicant Name', application.applicantName, fonts,
              boldValue: true),
          pdfLabelRow('Father Name', application.fatherName, fonts),
          pdfLabelRow('Guardian Phone', application.guardianPhone, fonts),
          pdfLabelRow(
              'Date of Birth', formatPdfDate(application.dateOfBirth), fonts),
          pdfLabelRow('Desired Class', application.desiredClassText, fonts,
              boldValue: true),
          pdfLabelRow('Previous School', application.previousSchool, fonts),
          if (rollNumber != null && rollNumber.trim().isNotEmpty)
            pdfLabelRow('Roll Number', rollNumber.trim(), fonts,
                boldValue: true),
          if (application.notes.trim().isNotEmpty)
            pdfLabelRow('Notes', application.notes, fonts),
          pw.SizedBox(height: 10),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 6),
          pw.Text(
            'Required Documents / ضروری دستاویزات',
            style: pdfTextStyle(
              fonts,
              pdfDisplayText(fonts, 'Required Documents / ضروری دستاویزات'),
              fontSize: 12,
              bold: true,
              color: PdfColors.teal900,
            ),
          ),
          pw.SizedBox(height: 6),
          for (final item in const [
            'B-Form / بے فارم',
            'Guardian CNIC / سرپرست کا شناختی کارڈ',
            'Previous Result / پچھلا نتیجہ',
            'Photo ID / تصویری شناخت',
          ])
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              child: pw.Row(
                children: [
                  pw.Container(
                    width: 13,
                    height: 13,
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey700),
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Text(
                    pdfDisplayText(fonts, item),
                    style: pdfTextStyle(fonts, pdfDisplayText(fonts, item)),
                  ),
                ],
              ),
            ),
          pw.SizedBox(height: 28),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pdfSignatureLine('Guardian Signature / سرپرست کے دستخط', fonts),
              pdfSignatureLine('Office Use / دفتری استعمال', fonts),
            ],
          ),
          pw.Spacer(),
          pw.Center(
            child: pw.Text(
              'This is a computer-generated admission form.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          ),
        ],
      ),
    ),
  );

  return doc.save();
}
