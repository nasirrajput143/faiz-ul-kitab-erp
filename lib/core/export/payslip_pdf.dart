import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/features/payroll_management/domain/entities/payroll.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Builds an A4 payslip PDF for [payslip] in payroll month [month]
/// with the [institution] letterhead. Urdu names use the bundled
/// Amiri font via pdf_common, like the fee receipt.
Future<Uint8List> buildPayslipPdf(
  Payslip payslip,
  String month,
  InstitutionSettings institution,
) async {
  final fonts = await loadPdfFonts();
  final doc = pw.Document(
    title: 'Payslip ${sanitizePdfText(month, allowArabic: false)}',
    author: sanitizePdfText(institution.institutionName,
        fallback: 'Faiz-ul-Kitab', allowArabic: false),
  );

  pw.Widget sectionTitle(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12, bottom: 4),
        child: pw.Text(
          text,
          style: const pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.teal900,
          ),
        ),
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
              'PAYSLIP',
              style: const pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 2,
                color: PdfColors.teal900,
              ),
            ),
          ),
          pw.SizedBox(height: 14),
          pdfLabelRow('Teacher Name', payslip.teacherName, fonts,
              boldValue: true, fallback: 'Teacher'),
          if (payslip.employeeId.trim().isNotEmpty)
            pdfLabelRow('Employee ID', payslip.employeeId, fonts),
          if (payslip.designation.trim().isNotEmpty)
            pdfLabelRow('Designation', payslip.designation, fonts),
          pdfLabelRow('Salary Month', month, fonts, boldValue: true),
          pdfLabelRow('Status', payslip.isPaid ? 'PAID' : 'PENDING', fonts,
              boldValue: true),
          sectionTitle('Earnings'),
          pdfLabelRow('Basic Salary', formatPdfMoney(payslip.basic), fonts),
          for (final row in payslip.allowances)
            pdfLabelRow(row.name, formatPdfMoney(row.amount), fonts),
          if (payslip.bonus > 0)
            pdfLabelRow('Bonus', formatPdfMoney(payslip.bonus), fonts),
          sectionTitle('Deductions'),
          for (final row in payslip.deductions)
            pdfLabelRow(row.name, formatPdfMoney(row.amount), fonts),
          if (payslip.absentDeduction > 0)
            pdfLabelRow(
              'Absent Deduction (${payslip.absentDays} days)',
              formatPdfMoney(payslip.absentDeduction),
              fonts,
            ),
          if (payslip.advanceRecovery > 0)
            pdfLabelRow('Advance Recovery',
                formatPdfMoney(payslip.advanceRecovery), fonts),
          if (payslip.deductions.isEmpty &&
              payslip.absentDeduction <= 0 &&
              payslip.advanceRecovery <= 0)
            pdfLabelRow('None', formatPdfMoney(0), fonts),
          pw.SizedBox(height: 10),
          pw.Divider(color: PdfColors.grey400),
          pdfLabelRow('Net Pay', formatPdfMoney(payslip.netAmount), fonts,
              boldValue: true),
          if (payslip.paidAt != null)
            pdfLabelRow('Paid Date', formatPdfDate(payslip.paidAt), fonts),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 36),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pdfSignatureLine('Teacher Signature', fonts),
              pdfSignatureLine('Authorized Signature', fonts),
            ],
          ),
          pw.Spacer(),
          pw.Center(
            child: pw.Text(
              'This is a computer-generated payslip.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          ),
        ],
      ),
    ),
  );

  return doc.save();
}
