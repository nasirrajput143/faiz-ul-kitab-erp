import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Student identity shown on a report card. Kept separate from
/// [ExamResultModel] so callers can pass the authoritative name/roll/
/// department even when individual result rows are sparse.
class ReportCardStudent {
  final String name;
  final String rollNumber;
  final String department;

  const ReportCardStudent({
    required this.name,
    required this.rollNumber,
    this.department = '',
  });
}

/// Overall percentage across [results] (0 when there are no marks).
double reportCardOverallPercentage(List<ExamResultModel> results) {
  final total = results.fold<double>(0, (sum, r) => sum + r.totalMarks);
  if (total <= 0) return 0;
  final obtained = results.fold<double>(0, (sum, r) => sum + r.obtainedMarks);
  return (obtained / total) * 100;
}

/// Letter grade for an overall percentage, through the ONE app-wide
/// grading scale (Phase 6c; [scale] is the institution's configured
/// scale when known, otherwise the default A+>=90 ... F<50).
String reportCardGrade(double percentage, [GradingScale? scale]) =>
    gradeForPercentage(percentage, scale);

/// Extra report-card context for Phase 6c exams. All optional: the
/// legacy report card (no exam selected) renders exactly as before.
class ReportCardExamInfo {
  final String examName;
  final String term;
  final String academicYear;

  /// Dense-rank class position (and section position when known).
  final int? position;
  final int? sectionPosition;
  final String sectionName;

  /// e.g. "Present 42 / 45 days (93.3%)" for the exam period, when
  /// attendance records make it computable.
  final String attendanceSummary;

  /// Overall Pass/Fail against subject pass marks, when known.
  final bool? isPass;

  /// Configured grading scale; null = default scale.
  final GradingScale? gradingScale;

  const ReportCardExamInfo({
    this.examName = '',
    this.term = '',
    this.academicYear = '',
    this.position,
    this.sectionPosition,
    this.sectionName = '',
    this.attendanceSummary = '',
    this.isPass,
    this.gradingScale,
  });
}

/// Builds an A4 report card PDF: institution letterhead, student info,
/// a subject table (subject, total, obtained, %, grade), totals with the
/// overall percentage/grade, and Class Teacher / Principal signature
/// lines. Returns the raw PDF bytes for printing/sharing.
///
/// Urdu/Arabic-script names, subjects and remarks are drawn in the
/// bundled Amiri font, shaped by the reshaper in arabic_text.dart;
/// Latin text uses Helvetica. See pdf_common.dart.
Future<Uint8List> buildReportCardPdf(
  ReportCardStudent student,
  List<ExamResultModel> results,
  InstitutionSettings institution, {
  ReportCardExamInfo? examInfo,
}) async {
  final fonts = await loadPdfFonts();
  final doc = pw.Document(
    title:
        'Report Card ${sanitizePdfText(student.rollNumber, allowArabic: false)}',
    // PDF metadata stays Latin-only.
    author: sanitizePdfText(institution.institutionName,
        fallback: 'Faiz-ul-Kitab', allowArabic: false),
  );

  final examTitles = results.map((r) => r.examTitle).toSet().toList()..sort();
  final legacyExamTitle = examTitles.isEmpty ? '' : examTitles.join(', ');
  final examTitle = (examInfo != null && examInfo.examName.trim().isNotEmpty)
      ? examInfo.examName.trim()
      : legacyExamTitle;
  final scale = examInfo?.gradingScale ?? institution.gradingScale;
  final department = student.department.isNotEmpty
      ? student.department
      : (results.isEmpty ? '' : results.first.department);
  final totalMarks = results.fold<double>(0, (sum, r) => sum + r.totalMarks);
  final obtainedMarks =
      results.fold<double>(0, (sum, r) => sum + r.obtainedMarks);
  final overall = reportCardOverallPercentage(results);
  final remarks = results
      .map((r) => r.teacherRemarks.trim())
      .where((r) => r.isNotEmpty)
      .toSet()
      .toList();

  pw.Widget cell(String text,
      {bool header = false,
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.left}) {
    final displayText = pdfDisplayText(fonts, text);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Text(
        displayText,
        textAlign: align,
        style: pdfTextStyle(
          fonts,
          displayText,
          fontSize: 10.5,
          bold: header || bold,
          color: header ? PdfColors.white : PdfColors.black,
        ),
      ),
    );
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (context) => [
        institutionHeader(institution, fonts),
        pw.SizedBox(height: 14),
        pw.Center(
          child: pw.Text(
            'REPORT CARD',
            style: const pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              letterSpacing: 2,
              color: PdfColors.teal900,
            ),
          ),
        ),
        pw.SizedBox(height: 14),
        pdfLabelRow('Student Name', student.name, fonts,
            boldValue: true, fallback: 'Student'),
        pdfLabelRow('Roll Number', student.rollNumber, fonts),
        if (department.isNotEmpty)
          pdfLabelRow('Department / Class', department, fonts),
        if (examTitle.isNotEmpty)
          pdfLabelRow('Examination', examTitle, fonts, boldValue: true),
        if (examInfo != null && examInfo.term.trim().isNotEmpty)
          pdfLabelRow('Term', examInfo.term, fonts),
        if ((examInfo?.academicYear.trim().isNotEmpty ?? false))
          pdfLabelRow('Academic Year', examInfo!.academicYear, fonts)
        else if (institution.academicYear.trim().isNotEmpty)
          pdfLabelRow('Academic Year', institution.academicYear, fonts),
        if (examInfo != null && examInfo.sectionName.trim().isNotEmpty)
          pdfLabelRow('Section', examInfo.sectionName, fonts),
        pw.SizedBox(height: 14),
        if (results.isEmpty)
          pw.Center(
            child: pw.Text('No examination results available.',
                style:
                    const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
          )
        else
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.6),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(1.2),
              2: pw.FlexColumnWidth(1.2),
              3: pw.FlexColumnWidth(1),
              4: pw.FlexColumnWidth(0.9),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.teal800),
                children: [
                  cell('Subject', header: true),
                  cell('Total', header: true, align: pw.TextAlign.right),
                  cell('Obtained', header: true, align: pw.TextAlign.right),
                  cell('%', header: true, align: pw.TextAlign.right),
                  cell('Grade', header: true, align: pw.TextAlign.center),
                ],
              ),
              for (final r in results)
                pw.TableRow(
                  children: [
                    cell(r.subject),
                    cell(formatPdfNumber(r.totalMarks),
                        align: pw.TextAlign.right),
                    cell(
                        r.isAbsent
                            ? 'Absent'
                            : formatPdfNumber(r.obtainedMarks),
                        align: pw.TextAlign.right),
                    cell(
                        r.isAbsent
                            ? '-'
                            : '${r.percentage.toStringAsFixed(1)}%',
                        align: pw.TextAlign.right),
                    cell(
                        r.isAbsent
                            ? 'Absent'
                            : reportCardGrade(r.percentage, scale),
                        align: pw.TextAlign.center),
                  ],
                ),
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.teal50),
                children: [
                  cell('TOTAL', bold: true),
                  cell(formatPdfNumber(totalMarks),
                      bold: true, align: pw.TextAlign.right),
                  cell(formatPdfNumber(obtainedMarks),
                      bold: true, align: pw.TextAlign.right),
                  cell('${overall.toStringAsFixed(1)}%',
                      bold: true, align: pw.TextAlign.right),
                  cell(reportCardGrade(overall, scale),
                      bold: true, align: pw.TextAlign.center),
                ],
              ),
            ],
          ),
        pw.SizedBox(height: 14),
        pdfLabelRow(
            'Overall Percentage', '${overall.toStringAsFixed(1)}%', fonts,
            boldValue: true),
        pdfLabelRow('Overall Grade', reportCardGrade(overall, scale), fonts,
            boldValue: true),
        if (examInfo?.isPass != null)
          pdfLabelRow('Result',
              examInfo!.isPass! ? 'Pass / کامیاب' : 'Fail / ناکام', fonts,
              boldValue: true),
        if (examInfo?.position != null)
          pdfLabelRow('Position in Class', '${examInfo!.position}', fonts,
              boldValue: true),
        if (examInfo?.sectionPosition != null)
          pdfLabelRow(
              'Position in Section', '${examInfo!.sectionPosition}', fonts,
              boldValue: true),
        if (examInfo != null && examInfo.attendanceSummary.trim().isNotEmpty)
          pdfLabelRow(
              'Attendance (Exam Period)', examInfo.attendanceSummary, fonts),
        if (remarks.isNotEmpty) ...[
          pw.SizedBox(height: 8),
          pw.Text('Teacher Remarks',
              style: const pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey700)),
          for (final remark in remarks)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 2),
              child: pw.Text(
                pdfDisplayText(fonts, remark),
                style: pdfTextStyle(fonts, pdfDisplayText(fonts, remark),
                    fontSize: 10.5),
              ),
            ),
        ],
        pw.SizedBox(height: 40),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pdfSignatureLine('Class Teacher', fonts),
            pdfSignatureLine('Principal', fonts),
          ],
        ),
      ],
    ),
  );

  return doc.save();
}
