import 'package:faiz_ul_kitab/core/utils/money_format.dart';

/// Pakistani mobile number handling + WhatsApp click-to-chat links.
///
/// Pure functions (no Flutter, no url_launcher) so they are unit-testable;
/// the UI layer launches the returned [Uri] with url_launcher.

/// Normalizes a Pakistani mobile number to international digits without
/// `+`, e.g. `923001234567` — the format wa.me expects.
///
/// Accepts the shapes staff actually type: `0300-1234567`,
/// `0300 123 4567`, `+92 300 1234567`, `00923001234567`,
/// `923001234567`, bare `3001234567`, and Urdu digits (۰۳۰۰…).
/// Returns null for anything that is not a Pakistani mobile
/// (03xx-xxxxxxx), including landlines and empty input.
String? normalizePakistaniPhone(String? raw) {
  if (raw == null) return null;
  var digits = _urduDigitsToAscii(raw).replaceAll(RegExp(r'[\s\-().]'), '');
  if (digits.isEmpty) return null;

  if (digits.startsWith('+')) {
    digits = digits.substring(1);
  }
  if (digits.startsWith('0092')) {
    digits = '92${digits.substring(4)}';
  } else if (digits.startsWith('0')) {
    // Local format 03xx-xxxxxxx -> 923xx-xxxxxxx.
    digits = '92${digits.substring(1)}';
  } else if (digits.startsWith('3') && digits.length == 10) {
    // Bare mobile without the leading 0: 3xx-xxxxxxx.
    digits = '92$digits';
  }

  // Final shape: country code 92 + mobile 3xx + 7 digits.
  if (!RegExp(r'^923\d{9}$').hasMatch(digits)) return null;
  return digits;
}

/// True when [raw] is a usable Pakistani mobile number.
bool isValidPakistaniPhone(String? raw) => normalizePakistaniPhone(raw) != null;

/// Builds a WhatsApp click-to-chat URI (`https://wa.me/<number>?text=…`)
/// for [phone] with a pre-filled [message], or null when the phone
/// number cannot be normalized.
Uri? buildWhatsAppUri({required String? phone, required String message}) {
  final number = normalizePakistaniPhone(phone);
  if (number == null) return null;
  return Uri.https('wa.me', '/$number', {'text': message});
}

/// The Urdu fee-reminder message sent to a student's guardian.
String feeReminderMessage({
  required String studentName,
  required String month,
  required num amountDue,
  String? institutionName,
}) {
  final institution =
      (institutionName == null || institutionName.trim().isEmpty)
          ? ''
          : ' (${institutionName.trim()})';
  return 'السلام علیکم! محترم سرپرست، $studentName کی $month کی فیس میں سے '
      '${formatPkr(amountDue)} واجب الادا ہے۔ '
      'براہ کرم جلد از جلد ادائیگی کر دیں۔ جزاک اللہ۔$institution';
}

/// Converts Urdu/Arabic-Indic digits (۰۱۲۳۴۵۶۷۸۹) to ASCII digits.
String _urduDigitsToAscii(String input) {
  const urduDigits = '۰۱۲۳۴۵۶۷۸۹';
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final char = String.fromCharCode(rune);
    final index = urduDigits.indexOf(char);
    buffer.write(index == -1 ? char : '$index');
  }
  return buffer.toString();
}
