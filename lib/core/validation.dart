import 'package:faiz_ul_kitab/core/utils/phone_utils.dart';

/// Shared form validators (Phase 5).
///
/// Each validator returns null when the value is acceptable, or a short
/// bilingual error string for `TextFormField.validator`. They are plain
/// functions of their inputs (no Flutter import) so they are
/// unit-testable directly; the `String? Function(String?)` shape matches
/// Flutter's FormFieldValidator.

/// Required text field.
String? requiredFieldValidator(String? value, {String label = 'This field'}) {
  if (value == null || value.trim().isEmpty) {
    return '$label is required / یہ خانہ ضروری ہے';
  }
  return null;
}

/// Email address. Pass `required: false` for optional email fields
/// (empty is then accepted, a malformed non-empty value is not).
String? emailValidator(String? value, {bool required = true}) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) {
    return required ? 'Email is required / ای میل ضروری ہے' : null;
  }
  final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  if (!emailPattern.hasMatch(trimmed)) {
    return 'Enter a valid email / درست ای میل درج کریں';
  }
  return null;
}

/// Pakistani mobile number (03xx-xxxxxxx, +92 3xx-xxxxxxx, with spaces
/// or dashes). This is the number WhatsApp reminders are sent to, so a
/// landline or a typo is rejected at entry time instead of failing
/// later. Pass `required: false` for optional phone fields.
String? pakistaniPhoneValidator(String? value, {bool required = true}) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) {
    return required ? 'Phone number is required / فون نمبر ضروری ہے' : null;
  }
  if (!isValidPakistaniPhone(trimmed)) {
    return 'Enter a valid mobile number (03xx-xxxxxxx) / '
        'درست موبائل نمبر درج کریں';
  }
  return null;
}

/// A positive amount field (fee, expense, …).
String? positiveAmountValidator(String? value, {String label = 'Amount'}) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return 'Please enter $label / رقم درج کریں';
  final amount = double.tryParse(trimmed.replaceAll(',', ''));
  if (amount == null) return 'Enter a valid amount / درست رقم درج کریں';
  if (amount <= 0)
    return '$label must be greater than zero / رقم صفر سے زیادہ ہو';
  return null;
}

/// Fee payment amount: positive, and — when the voucher's remaining
/// balance is known — never more than what is still due (overpayment
/// block). The datasource re-checks against the live voucher before
/// saving, because this form may not know the balance.
String? feePaymentValidator(String? value, {double? remainingAmount}) {
  final base = positiveAmountValidator(value, label: 'amount');
  if (base != null) return base;
  if (remainingAmount != null) {
    final amount = double.parse(value!.trim().replaceAll(',', ''));
    if (amount > remainingAmount) {
      return 'Amount is more than the remaining balance '
          '(${remainingAmount.toStringAsFixed(0)}) / '
          'رقم بقایا سے زیادہ ہے';
    }
  }
  return null;
}

/// Exam marks: obtained marks must be between 0 and the total marks.
/// Returns null when the pair is valid.
String? marksValidator({required num? obtained, required num? total}) {
  if (total == null || total <= 0) {
    return 'Total marks must be greater than zero / کل نمبر درست درج کریں';
  }
  if (obtained == null) {
    return 'Enter obtained marks / حاصل کردہ نمبر درج کریں';
  }
  if (obtained < 0) {
    return 'Obtained marks cannot be negative / نمبر منفی نہیں ہو سکتے';
  }
  if (obtained > total) {
    return 'Obtained marks cannot exceed total marks ($total) / '
        'حاصل کردہ نمبر کل نمبر سے زیادہ نہیں ہو سکتے';
  }
  return null;
}

/// Pakistani CNIC (#####-#######-#), optional by default: empty is
/// accepted, a non-empty value must contain exactly 13 digits
/// (dashes/spaces allowed). Light validation only — NADRA check
/// digits are not verified.
String? cnicValidator(String? value, {bool required = false}) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) {
    return required ? 'CNIC is required / شناختی کارڈ نمبر ضروری ہے' : null;
  }
  final digits = trimmed.replaceAll(RegExp(r'[\s-]'), '');
  if (!RegExp(r'^\d{13}$').hasMatch(digits)) {
    return 'Enter a valid CNIC (13 digits) / درست شناختی کارڈ نمبر درج کریں';
  }
  return null;
}

/// Optional non-negative amount (e.g. basic salary): empty accepted,
/// otherwise must parse and be >= 0.
String? optionalAmountValidator(String? value, {String label = 'Amount'}) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  final amount = double.tryParse(trimmed.replaceAll(',', ''));
  if (amount == null) return 'Enter a valid $label / درست رقم درج کریں';
  if (amount < 0) return '$label cannot be negative / رقم منفی نہیں ہو سکتی';
  return null;
}
