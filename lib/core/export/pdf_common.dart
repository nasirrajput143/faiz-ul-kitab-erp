import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Shared helpers for the Phase 3 PDF exports (fee receipt, report card).
///
/// Limitation: PDFs are rendered with the built-in Helvetica font, which
/// only covers Latin (WinAnsi) characters. Urdu/Arabic-script text cannot
/// be rendered by it and the `pdf` package throws on such glyphs, so
/// [sanitizePdfText] strips characters Helvetica cannot draw instead of
/// crashing. An institution or student name written only in Urdu will
/// therefore fall back to the supplied Latin fallback (or '-'). Embedding
/// an Urdu font (e.g. Noto Nastaliq Urdu) as an asset is the proper fix
/// and can be dropped in later without changing these call sites.

/// Returns [input] reduced to printable ASCII that Helvetica can render.
///
/// Common punctuation is mapped to an ASCII equivalent first; everything
/// else outside printable ASCII (Urdu/Arabic script, emoji, control
/// characters) is removed and whitespace is collapsed. If nothing
/// printable remains, [fallback] is returned (itself sanitized), or '-'
/// when no usable fallback was given.
String sanitizePdfText(String? input, {String fallback = ''}) {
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
    for (final unit in mapped.codeUnits) {
      if (unit >= 0x20 && unit <= 0x7E) {
        buffer.writeCharCode(unit);
      }
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  final cleaned = clean(input ?? '');
  if (cleaned.isNotEmpty) return cleaned;
  final cleanedFallback = clean(fallback);
  return cleanedFallback.isNotEmpty ? cleanedFallback : '-';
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
/// Empty address/contact fields are simply omitted.
pw.Widget institutionHeader(InstitutionSettings institution) {
  final name =
      sanitizePdfText(institution.institutionName, fallback: 'Faiz-ul-Kitab');
  final address = sanitizePdfText(institution.address);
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
        style: const pw.TextStyle(
          fontSize: 20,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.teal900,
        ),
      ),
      if (address != '-')
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2),
          child: pw.Text(address,
              textAlign: pw.TextAlign.center,
              style:
                  const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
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

/// One `Label ........ Value` row.
pw.Widget pdfLabelRow(String label, String value, {bool boldValue = false}) {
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
            value,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: boldValue ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ),
      ],
    ),
  );
}

/// A signature line with a caption underneath, e.g. "Class Teacher".
pw.Widget pdfSignatureLine(String caption) {
  return pw.SizedBox(
    width: 170,
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: 28),
        pw.Divider(color: PdfColors.grey800, thickness: 0.8),
        pw.SizedBox(height: 4),
        pw.Text(sanitizePdfText(caption),
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
      ],
    ),
  );
}
