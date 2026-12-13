import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Phase 6c ID cards: CR80-ish cards (85.6 x 54 mm landscape) laid
/// out 2 columns x 5 rows on A4 with dashed cut guides. Works with
/// no new SQL — photo bytes are optional (signed-URL download by the
/// caller); without a photo an initials circle is drawn. Urdu names
/// render in Amiri via pdf_common.

class IdCardData {
  final String name;

  /// Roll number (student) or employee ID (teacher).
  final String idNumber;
  final String idLabel;

  /// Class/section (student) or designation/department (teacher).
  final String line1;
  final String line2;

  /// Guardian phone (student) or phone (teacher); may be empty.
  final String phone;
  final String phoneLabel;

  /// 'STUDENT' / 'TEACHER' badge text.
  final String badge;

  /// Photo image bytes (JPEG/PNG) when available.
  final Uint8List? photoBytes;

  const IdCardData({
    required this.name,
    required this.idNumber,
    this.idLabel = 'Roll No',
    this.line1 = '',
    this.line2 = '',
    this.phone = '',
    this.phoneLabel = 'Guardian',
    this.badge = 'STUDENT',
    this.photoBytes,
  });
}

String _initials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

/// Builds the ID-card sheets PDF for [cards] (bulk by class/section,
/// or a single card from a profile).
Future<Uint8List> buildIdCardsPdf(
  List<IdCardData> cards,
  InstitutionSettings institution,
) async {
  final fonts = await loadPdfFonts();
  final doc = pw.Document(
    title: 'ID Cards',
    author: sanitizePdfText(institution.institutionName,
        fallback: 'Faiz-ul-Kitab', allowArabic: false),
  );

  // CR80 landscape at 72dpi: 85.6mm x 54mm.
  const cardWidth = 85.6 * PdfPageFormat.mm;
  const cardHeight = 54 * PdfPageFormat.mm;
  const perPage = 10; // 2 columns x 5 rows

  pw.Widget text(String value,
      {double size = 9,
      bool bold = false,
      PdfColor? color,
      String fallback = ''}) {
    final display = pdfDisplayText(fonts, value, fallback: fallback);
    return pw.Text(
      display,
      maxLines: 1,
      overflow: pw.TextOverflow.clip,
      style: pdfTextStyle(fonts, display,
          fontSize: size, bold: bold, color: color),
    );
  }

  pw.Widget card(IdCardData data) {
    final institutionName = pdfDisplayText(fonts, institution.institutionName,
        fallback: 'Faiz-ul-Kitab');
    pw.Widget photo;
    if (data.photoBytes != null && data.photoBytes!.isNotEmpty) {
      try {
        photo = pw.ClipRRect(
          horizontalRadius: 6,
          verticalRadius: 6,
          child: pw.Image(
            pw.MemoryImage(data.photoBytes!),
            width: 62,
            height: 74,
            fit: pw.BoxFit.cover,
          ),
        );
      } catch (_) {
        photo = _initialsCircle(data.name);
      }
    } else {
      photo = _initialsCircle(data.name);
    }

    return pw.Container(
      width: cardWidth,
      height: cardHeight,
      // Dashed cut guide around every card.
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey500, width: 0.6),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: const pw.BoxDecoration(
              color: PdfColors.teal800,
              borderRadius: pw.BorderRadius.only(
                topLeft: pw.Radius.circular(8),
                topRight: pw.Radius.circular(8),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Text(
                    institutionName,
                    maxLines: 1,
                    overflow: pw.TextOverflow.clip,
                    style: pdfTextStyle(fonts, institutionName,
                        fontSize: 10, bold: true, color: PdfColors.white),
                  ),
                ),
                pw.Text(
                  data.badge,
                  style: const pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.amber200,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
          pw.Expanded(
            child: pw.Padding(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  photo,
                  pw.SizedBox(width: 8),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        text(data.name, size: 12, bold: true, fallback: 'Name'),
                        pw.SizedBox(height: 2),
                        text('${data.idLabel}: ${data.idNumber}', size: 9),
                        if (data.line1.trim().isNotEmpty)
                          text(data.line1, size: 9),
                        if (data.line2.trim().isNotEmpty)
                          text(data.line2, size: 9),
                        if (data.phone.trim().isNotEmpty)
                          text('${data.phoneLabel}: ${data.phone}', size: 8.5),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  if (cards.isEmpty) {
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (_) => pw.Center(
        child: pw.Text('No ID cards to print.',
            style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
      ),
    ));
    return doc.save();
  }

  for (var start = 0; start < cards.length; start += perPage) {
    final pageCards = cards.skip(start).take(perPage).toList();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.Column(
          children: [
            for (var row = 0; row < 5; row++)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 10),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    if (row * 2 < pageCards.length)
                      card(pageCards[row * 2])
                    else
                      pw.SizedBox(width: cardWidth, height: cardHeight),
                    if (row * 2 + 1 < pageCards.length)
                      card(pageCards[row * 2 + 1])
                    else
                      pw.SizedBox(width: cardWidth, height: cardHeight),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  return doc.save();
}

pw.Widget _initialsCircle(String name) {
  return pw.Container(
    width: 62,
    height: 74,
    decoration: pw.BoxDecoration(
      color: PdfColors.teal50,
      borderRadius: pw.BorderRadius.circular(6),
      border: pw.Border.all(color: PdfColors.teal200, width: 0.8),
    ),
    alignment: pw.Alignment.center,
    child: pw.Text(
      _initials(name),
      style: const pw.TextStyle(
        fontSize: 22,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.teal800,
      ),
    ),
  );
}
