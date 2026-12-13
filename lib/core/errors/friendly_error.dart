import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// An error whose message is already written for the user (Urdu first,
/// English second). Datasources throw this for expected, explainable
/// failures — duplicate roll number, fee overpayment, and so on — and
/// [friendlyError] passes it through unchanged instead of replacing it
/// with a generic message.
class UserFacingException implements Exception {
  final String urduMessage;
  final String englishMessage;

  const UserFacingException({
    required this.urduMessage,
    required this.englishMessage,
  });

  @override
  String toString() => englishMessage;
}

/// A [UserFacingException] for "this unique value already exists"
/// (student roll number, teacher employee ID). Thrown by the app-side
/// duplicate checks before save; the database unique indexes added by
/// supabase/phase5_trust_foundation.sql are the backstop and their
/// 23505 violations are mapped to the same wording by [friendlyError].
class DuplicateRecordException extends UserFacingException {
  const DuplicateRecordException({
    required super.urduMessage,
    required super.englishMessage,
  });
}

/// A user-ready error: a friendly Urdu line plus a small English detail
/// (kept short so it fits a snackbar / error widget).
class FriendlyError {
  final String urduMessage;
  final String englishDetail;

  const FriendlyError({
    required this.urduMessage,
    required this.englishDetail,
  });

  /// Urdu line, then the English detail on the next line (if any).
  String get message =>
      englishDetail.isEmpty ? urduMessage : '$urduMessage\n$englishDetail';

  @override
  String toString() => message;
}

/// Maps any thrown error to a [FriendlyError].
///
/// Pure function of the error object (plus the optional [action], a short
/// English verb phrase such as 'load students' used in the detail line),
/// so it is unit-testable without a backend: construct a
/// `PostgrestException(message: ..., code: '23505')`, an
/// `AuthException('Invalid login credentials')`, a [TimeoutException],
/// etc. and assert on the result.
///
/// Raw `e.toString()` must never reach the UI: PostgREST/Auth messages
/// leak table names, constraint names and SQL detail that mean nothing
/// to madrasa staff.
FriendlyError friendlyError(Object error, {String? action}) {
  if (error is UserFacingException) {
    return FriendlyError(
      urduMessage: error.urduMessage,
      englishDetail: error.englishMessage,
    );
  }
  if (error is PostgrestException) {
    return _fromPostgrest(error, action);
  }
  if (error is AuthException) {
    return _fromAuth(error, action);
  }
  if (_isNetworkError(error)) {
    return const FriendlyError(
      urduMessage:
          'انٹرنیٹ کنکشن کا مسئلہ ہے۔ کنکشن چیک کر کے دوبارہ کوشش کریں۔',
      englishDetail: 'Network problem. Check your connection and try again.',
    );
  }

  // Expected failures thrown by our own datasources (StateError /
  // ArgumentError / Exception with a plain-English explanation) keep
  // their explanation as the detail line.
  final ownMessage = _ownMessage(error);
  if (ownMessage != null && ownMessage.isNotEmpty) {
    return FriendlyError(
      urduMessage: 'عمل مکمل نہیں ہو سکا۔',
      englishDetail: _shorten(ownMessage),
    );
  }

  return FriendlyError(
    urduMessage: 'عمل مکمل نہیں ہو سکا۔ دوبارہ کوشش کریں۔',
    englishDetail: _actionDetail(action, 'Something went wrong.'),
  );
}

/// Convenience: just the display string for a snackbar / error widget.
String friendlyErrorMessage(Object error, {String? action}) =>
    friendlyError(error, action: action).message;

FriendlyError _fromPostgrest(PostgrestException error, String? action) {
  final code = (error.code ?? '').trim();
  final text = '${error.message} ${error.details ?? ''} ${error.hint ?? ''}'
      .toLowerCase();

  // Unique violation — the Phase 5 indexes on students.roll_number /
  // teachers.employee_id land here when a duplicate slips past the
  // app-side check (e.g. two admissions saved at the same moment).
  if (code == '23505' || text.contains('duplicate key')) {
    if (text.contains('roll_number') || text.contains('students_roll')) {
      return const FriendlyError(
        urduMessage:
            'یہ رول نمبر پہلے سے موجود ہے۔ براہ کرم مختلف رول نمبر درج کریں۔',
        englishDetail:
            'This roll number already exists. Please use a different one.',
      );
    }
    if (text.contains('employee_id') || text.contains('teachers_employee')) {
      return const FriendlyError(
        urduMessage:
            'یہ ملازم نمبر (Employee ID) پہلے سے موجود ہے۔ براہ کرم مختلف نمبر درج کریں۔',
        englishDetail:
            'This employee ID already exists. Please use a different one.',
      );
    }
    return const FriendlyError(
      urduMessage: 'یہ ریکارڈ پہلے سے موجود ہے۔',
      englishDetail: 'This record already exists (duplicate entry).',
    );
  }

  // RLS / privilege denial.
  if (code == '42501' ||
      text.contains('row-level security') ||
      text.contains('permission denied')) {
    return const FriendlyError(
      urduMessage: 'آپ کو اس عمل کی اجازت نہیں ہے۔',
      englishDetail: 'Permission denied. Your role is not allowed to do this.',
    );
  }

  // Table/column missing: a setup SQL file has not been run yet.
  if (code == '42P01' ||
      code == 'PGRST205' ||
      code == 'PGRST204' ||
      text.contains('could not find the table') ||
      text.contains('does not exist') ||
      text.contains('schema cache')) {
    return const FriendlyError(
      urduMessage:
          'ڈیٹا بیس کی ترتیب مکمل نہیں ہے۔ براہ کرم منتظم سے رابطہ کریں۔',
      englishDetail:
          'Database setup is incomplete. Please ask the administrator '
          'to run the pending supabase/*.sql file.',
    );
  }

  // Expired / invalid session token.
  if (code == 'PGRST301' ||
      text.contains('jwt expired') ||
      text.contains('invalid jwt')) {
    return const FriendlyError(
      urduMessage: 'آپ کا سیشن ختم ہو گیا ہے۔ دوبارہ لاگ ان کریں۔',
      englishDetail: 'Your session has expired. Please sign in again.',
    );
  }

  if (code == 'PGRST116') {
    return const FriendlyError(
      urduMessage: 'ریکارڈ نہیں ملا یا آپ کو اس تک رسائی نہیں ہے۔',
      englishDetail: 'Record not found, or you do not have access to it.',
    );
  }
  if (code == '23503') {
    return const FriendlyError(
      urduMessage:
          'یہ ریکارڈ کسی اور ریکارڈ سے منسلک ہے، اس لیے یہ عمل ممکن نہیں۔',
      englishDetail: 'This record is linked to another record.',
    );
  }
  if (code == '23502') {
    return const FriendlyError(
      urduMessage: 'کچھ ضروری معلومات رہ گئی ہیں۔ تمام خانے پُر کریں۔',
      englishDetail: 'Some required information is missing.',
    );
  }
  if (code == '23514' || code == '22P02' || code == '22003') {
    return const FriendlyError(
      urduMessage: 'درج کردہ معلومات درست نہیں ہیں۔ دوبارہ چیک کریں۔',
      englishDetail: 'Some entered values are not valid. Please re-check.',
    );
  }

  return FriendlyError(
    urduMessage: 'عمل مکمل نہیں ہو سکا۔ دوبارہ کوشش کریں۔',
    englishDetail: _actionDetail(
      action,
      code.isEmpty ? 'Database error.' : 'Database error ($code).',
    ),
  );
}

FriendlyError _fromAuth(AuthException error, String? action) {
  final text = error.message.toLowerCase();

  if (text.contains('invalid login credentials') ||
      text.contains('invalid credentials')) {
    return const FriendlyError(
      urduMessage: 'ای میل یا پاس ورڈ درست نہیں ہے۔',
      englishDetail: 'Incorrect email or password.',
    );
  }
  if (text.contains('email not confirmed') || text.contains('not confirmed')) {
    return const FriendlyError(
      urduMessage: 'ای میل کی تصدیق باقی ہے۔ اپنا ای میل چیک کریں۔',
      englishDetail: 'Email confirmation is pending. Check your inbox.',
    );
  }
  if (text.contains('already registered') ||
      text.contains('already exists') ||
      error.code == 'user_already_exists') {
    return const FriendlyError(
      urduMessage: 'یہ ای میل پہلے سے رجسٹرڈ ہے۔',
      englishDetail: 'This email is already registered.',
    );
  }
  if (text.contains('password') &&
      (text.contains('weak') ||
          text.contains('at least') ||
          text.contains('too short'))) {
    return const FriendlyError(
      urduMessage: 'پاس ورڈ کمزور ہے۔ مضبوط پاس ورڈ منتخب کریں۔',
      englishDetail: 'Password is too weak. Choose a stronger password.',
    );
  }
  if (text.contains('rate limit') ||
      text.contains('too many') ||
      error.statusCode == '429') {
    return const FriendlyError(
      urduMessage: 'بہت زیادہ کوششیں ہو گئی ہیں۔ کچھ دیر بعد دوبارہ کوشش کریں۔',
      englishDetail: 'Too many attempts. Please try again later.',
    );
  }
  if (_isNetworkText(text)) {
    return const FriendlyError(
      urduMessage:
          'انٹرنیٹ کنکشن کا مسئلہ ہے۔ کنکشن چیک کر کے دوبارہ کوشش کریں۔',
      englishDetail: 'Network problem. Check your connection and try again.',
    );
  }

  return FriendlyError(
    urduMessage: 'لاگ ان / اکاؤنٹ کا عمل مکمل نہیں ہو سکا۔',
    englishDetail: _actionDetail(action, 'Account error.'),
  );
}

/// Network failures arrive as several unrelated types depending on the
/// platform (SocketException on mobile, ClientException from package:http,
/// TimeoutException, ...). Detect by type name + message text instead of
/// importing dart:io, which is unavailable on web.
bool _isNetworkError(Object error) {
  if (error is TimeoutException) return true;
  final type = error.runtimeType.toString();
  if (type.contains('SocketException') ||
      type.contains('ClientException') ||
      type.contains('HttpException') ||
      type.contains('HandshakeException')) {
    return true;
  }
  return _isNetworkText(error.toString().toLowerCase());
}

bool _isNetworkText(String text) {
  return text.contains('failed host lookup') ||
      text.contains('network is unreachable') ||
      text.contains('connection refused') ||
      text.contains('connection reset') ||
      text.contains('connection closed') ||
      text.contains('connection timed out') ||
      text.contains('failed to fetch') ||
      text.contains('network error') ||
      text.contains('no internet');
}

/// The plain-English explanation of an error our own code threw, or null
/// when the error is not one of ours / carries no safe message.
String? _ownMessage(Object error) {
  String? message;
  if (error is StateError) {
    message = error.message;
  } else if (error is ArgumentError) {
    message = error.message?.toString();
  } else if (error is FormatException) {
    message = 'Some entered values are not in the correct format.';
  } else {
    final raw = error.toString();
    if (raw.startsWith('Exception: ')) {
      message = raw.substring('Exception: '.length);
    }
  }
  if (message == null) return null;
  final trimmed = message.trim();
  // Never echo raw backend payloads that slipped into a generic error.
  if (trimmed.contains('PostgrestException') ||
      trimmed.contains('AuthException') ||
      trimmed.contains('SocketException')) {
    return null;
  }
  return trimmed;
}

String _actionDetail(String? action, String fallback) {
  final trimmed = action?.trim() ?? '';
  if (trimmed.isEmpty) return fallback;
  return 'Could not $trimmed. $fallback';
}

/// Keeps the English detail snackbar-sized.
String _shorten(String text, {int maxLength = 180}) {
  final singleLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (singleLine.length <= maxLength) return singleLine;
  return '${singleLine.substring(0, maxLength - 1)}…';
}
