import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/core/export/arabic_text.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Shared helpers for the PDF exports (fee receipt, report card).
///
/// Urdu/Arabic-script text is rendered with the bundled Amiri font
/// (assets/fonts/Amiri-Regular.ttf / Amiri-Bold.ttf, SIL Open Font
/// License 1.1 — see assets/fonts/Amiri-OFL.txt; static TTFs from
/// https://github.com/google/fonts/tree/main/ofl/amiri). Amiri was
/// chosen because it is a static (non-variable) TTF the `pdf` package
/// embeds reliably, covers the Urdu-specific letters, and contains the
/// Arabic presentation forms the in-house reshaper in arabic_text.dart
/// needs (the pdf package itself does no Arabic shaping — see that file
/// for the full explanation and limitations). Latin text keeps using the
/// built-in Helvetica so existing documents look unchanged.
///
/// If the font assets cannot be loaded for any reason, [loadPdfFonts]
/// returns [PdfFonts.none] and exports degrade to the previous
/// Latin-only behaviour (Arabic script stripped, Latin fallback shown)
/// instead of crashing.

/// Fonts available to a PDF export. [urdu]/[urduBold] are null when the
/// Amiri assets failed to load.
class PdfFonts {
  final pw.Font? urdu;
  final pw.Font? urduBold;

  const PdfFonts({this.urdu, this.urduBold});

  const PdfFonts.none()
      : urdu = null,
        urduBold = null;

  bool get hasUrdu => urdu != null;

  /// Font for [text]: Amiri when it contains Arabic script (bold variant
  /// when [bold]), otherwise null (= the document's Helvetica default).
  pw.Font? fontFor(String text, {bool bold = false}) {
    if (!hasUrdu || !containsArabicScript(text)) return null;
    return bold ? (urduBold ?? urdu) : urdu;
  }
}

Future<PdfFonts>? _fontsFuture;

/// Loads (once, cached) the bundled Amiri fonts for PDF embedding.
Future<PdfFonts> loadPdfFonts() {
  return _fontsFuture ??= () async {
    try {
      final regular = await rootBundle.load('assets/fonts/Amiri-Regular.ttf');
      final bold = await rootBundle.load('assets/fonts/Amiri-Bold.ttf');
      return PdfFonts(
        urdu: pw.Font.ttf(regular),
        urduBold: pw.Font.ttf(bold),
      );
    } catch (_) {
      // Missing/corrupt asset: fall back to Latin-only exports.
      return const PdfFonts.none();
    }
  }();
}

/// Returns [input] reduced to characters the export fonts can render:
/// printable ASCII, plus Arabic-script characters when [allowArabic]
/// (the default; pass false for PDF metadata and for the Latin-only
/// fallback path). Common punctuation is mapped to an ASCII equivalent
/// first; everything else (emoji, control characters, unsupported
/// scripts) is removed and whitespace is collapsed. If nothing printable
/// remains, [fallback] is returned (itself sanitized), or '-' when no
/// usable fallback was given.
///
/// Note: the returned Arabic text is still in logical order. Use
/// [pdfDisplayText] for anything actually drawn on the page.
String sanitizePdfText(
  String? input, {
  String fallback = '',
  bool allowArabic = true,
}) {
  String clean(String value) {
    final mapped = value
        .replaceAll('•', '-')
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('‘', "'")
        .replaceAll('’', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('…', '...')
        .replaceAll('\t', ' ');
    final buffer = StringBuffer();
    for (final rune in mapped.runes) {
      final isAscii = rune >= 0x20 && rune <= 0x7E;
      final isArabic = allowArabic && _isSupportedArabicRune(rune);
      if (isAscii || isArabic) buffer.writeCharCode(rune);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  final cleaned = clean(input ?? '');
  if (cleaned.isNotEmpty) return cleaned;
  final cleanedFallback = clean(fallback);
  return cleanedFallback.isNotEmpty ? cleanedFallback : '-';
}

/// Arabic-script ranges Amiri covers and the reshaper understands.
/// Zero-width joiner/non-joiner are kept: the reshaper uses them.
bool _isSupportedArabicRune(int rune) =>
    (rune >= 0x0600 && rune <= 0x06FF) ||
    (rune >= 0xFB50 && rune <= 0xFDFF) ||
    (rune >= 0xFE70 && rune <= 0xFEFF) ||
    rune == 0x200C ||
    rune == 0x200D;

/// Sanitizes [input] and, when it contains Arabic script and the Urdu
/// font is available, shapes it into visual order ready to draw
/// left-to-right (see arabic_text.dart — do not add TextDirection.rtl
/// on top of the result).
String pdfDisplayText(
  PdfFonts fonts,
  String? input, {
  String fallback = '',
}) {
  final sanitized = sanitizePdfText(
    input,
    fallback: fallback,
    allowArabic: fonts.hasUrdu,
  );
  return fonts.hasUrdu ? shapeArabicForPdf(sanitized) : sanitized;
}

/// Text style for a (display) string, picking Amiri for Arabic script.
pw.TextStyle pdfTextStyle(
  PdfFonts fonts,
  String displayText, {
  double fontSize = 11,
  bool bold = false,
  PdfColor? color,
}) {
  return pw.TextStyle(
    font: fonts.fontFor(displayText, bold: bold),
    fontSize: fontSize,
    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    color: color,
  );
}

/// `yyyy-MM-dd` without depending on intl.
String formatPdfDate(DateTime? date) {
  if (date == null) return '-';
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Money with thousands separators, e.g. `PKR 12,500` (`.50` kept when the
/// amount has a fractional part).
String formatPdfMoney(double amount) {
  final negative = amount < 0;
  final abs = amount.abs();
  final whole = abs.truncate();
  final fraction = abs - whole;
  final digits = whole.toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(',');
    grouped.write(digits[i]);
  }
  final cents = fraction > 0.0005
      ? '.${(fraction * 100).round().toString().padLeft(2, '0')}'
      : '';
  return 'PKR ${negative ? '-' : ''}$grouped$cents';
}

/// Marks/percentages: whole numbers without a decimal tail.
String formatPdfNumber(double value) {
  if (value == value.truncateToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(1);
}

/// Short, human-friendly receipt number derived from a voucher id.
/// UUIDs become their first block, upper-cased (e.g. `RCPT-1A2B3C4D`);
/// shorter ids are used as-is.
String shortReceiptNumber(String voucherId) {
  final id = voucherId.trim();
  if (id.isEmpty) return 'RCPT-UNKNOWN';
  final firstBlock = id.split('-').first;
  final short = firstBlock.length > 8 ? firstBlock.substring(0, 8) : firstBlock;
  return 'RCPT-${short.toUpperCase()}';
}

/// Institution letterhead used at the top of every exported PDF.
/// Empty address/contact fields are simply omitted. An Urdu institution
/// name/address is drawn in Amiri, shaped and centred.
pw.Widget institutionHeader(InstitutionSettings institution, PdfFonts fonts) {
  final name = pdfDisplayText(fonts, institution.institutionName,
      fallback: 'Faiz-ul-Kitab');
  final address = pdfDisplayText(fonts, institution.address);
  final phone = sanitizePdfText(institution.contactPhone);
  final email = sanitizePdfText(institution.email);
  final contactParts = [
    if (phone != '-') 'Phone: $phone',
    if (email != '-') 'Email: $email',
  ];

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      pw.Text(
        name,
        textAlign: pw.TextAlign.center,
        style: pdfTextStyle(fonts, name,
            fontSize: 20, bold: true, color: PdfColors.teal900),
      ),
      if (address != '-')
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2),
          child: pw.Text(address,
              textAlign: pw.TextAlign.center,
              style: pdfTextStyle(fonts, address,
                  fontSize: 10, color: PdfColors.grey700)),
        ),
      if (contactParts.isNotEmpty)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2),
          child: pw.Text(contactParts.join('  |  '),
              textAlign: pw.TextAlign.center,
              style:
                  const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
        ),
      pw.SizedBox(height: 8),
      pw.Divider(color: PdfColors.teal800, thickness: 1.2),
    ],
  );
}

/// One `Label ........ Value` row. [value] is raw user/data text: it is
/// sanitized and, if Urdu, shaped and set in Amiri automatically.
pw.Widget pdfLabelRow(
  String label,
  String value,
  PdfFonts fonts, {
  bool boldValue = false,
  String fallback = '',
}) {
  final displayValue = pdfDisplayText(fonts, value, fallback: fallback);
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 160,
          child: pw.Text(label,
              style:
                  const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
        ),
        pw.Expanded(
          child: pw.Text(
            displayValue,
            style: pdfTextStyle(fonts, displayValue,
                fontSize: 11, bold: boldValue),
          ),
        ),
      ],
    ),
  );
}

/// A signature line with a caption underneath, e.g. "Class Teacher".
pw.Widget pdfSignatureLine(String caption, PdfFonts fonts) {
  final displayCaption = pdfDisplayText(fonts, caption);
  return pw.SizedBox(
    width: 170,
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: 28),
        pw.Divider(color: PdfColors.grey800, thickness: 0.8),
        pw.SizedBox(height: 4),
        pw.Text(displayCaption,
            style: pdfTextStyle(fonts, displayCaption,
                fontSize: 10, color: PdfColors.grey700)),
      ],
    ),
  );
}
