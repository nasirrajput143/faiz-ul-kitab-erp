import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/utils/phone_utils.dart';
import 'package:faiz_ul_kitab/core/validation.dart';

void main() {
  group('friendlyError', () {
    test('unique roll violation maps to Urdu duplicate message', () {
      final e = PostgrestException(
        message:
            'duplicate key value violates unique constraint "students_roll_number_unique_idx"',
        code: '23505',
      );
      final msg = friendlyErrorMessage(e);
      expect(msg, contains('رول نمبر'));
    });

    test('unique employee violation maps to employee message', () {
      final e = PostgrestException(
        message:
            'duplicate key value violates unique constraint "teachers_employee_id_unique_idx"',
        code: '23505',
      );
      expect(friendlyErrorMessage(e), contains('ملازم'));
    });

    test('permission denied 42501 is friendly', () {
      final e = PostgrestException(
          message: 'permission denied for table attendance_records',
          code: '42501');
      final msg = friendlyErrorMessage(e);
      expect(msg, isNot(contains('PostgrestException')));
      expect(msg.length, greaterThan(10));
    });

    test('missing table points at setup SQL', () {
      final e = PostgrestException(
          message: 'relation "public.parent_links" does not exist',
          code: '42P01');
      expect(friendlyErrorMessage(e).toLowerCase(), contains('sql'));
    });

    test('invalid credentials auth error is friendly Urdu', () {
      final e = AuthException('Invalid login credentials');
      expect(friendlyErrorMessage(e), contains('ای میل'));
    });

    test('timeout maps to network message', () {
      expect(
          friendlyErrorMessage(TimeoutException('slow')), contains('انٹرنیٹ'));
    });

    test('UserFacingException passes through', () {
      const e = UserFacingException(
          urduMessage: 'خاص پیغام', englishMessage: 'Custom message');
      expect(friendlyErrorMessage(e), contains('خاص پیغام'));
    });
  });

  group('phone normalization', () {
    test('local 03xx', () {
      expect(normalizePakistaniPhone('0300-1234567'), '923001234567');
    });
    test('+92 with spaces', () {
      expect(normalizePakistaniPhone('+92 300 1234567'), '923001234567');
    });
    test('0092 prefix', () {
      expect(normalizePakistaniPhone('00923001234567'), '923001234567');
    });
    test('landline rejected', () {
      expect(normalizePakistaniPhone('042-35781234'), isNull);
    });
    test('empty rejected', () {
      expect(normalizePakistaniPhone(''), isNull);
      expect(normalizePakistaniPhone(null), isNull);
    });
    test('whatsapp uri', () {
      final uri = buildWhatsAppUri(phone: '03001234567', message: 'سلام');
      expect(uri.toString(), startsWith('https://wa.me/923001234567?text='));
    });
  });

  group('validation', () {
    test('marks cannot exceed total', () {
      expect(marksValidator(obtained: 110, total: 100), isNotNull);
      expect(marksValidator(obtained: 80, total: 100), isNull);
    });
    test('fee overpayment blocked', () {
      expect(feePaymentValidator('6000', remainingAmount: 5000), isNotNull);
      expect(feePaymentValidator('5000', remainingAmount: 5000), isNull);
      expect(feePaymentValidator('0', remainingAmount: 5000), isNotNull);
    });
    test('email and phone validators', () {
      expect(emailValidator('not-an-email'), isNotNull);
      expect(emailValidator('a@b.com'), isNull);
      expect(pakistaniPhoneValidator('03001234567'), isNull);
      expect(pakistaniPhoneValidator('12345'), isNotNull);
    });
  });

  group('money format', () {
    test('formatPkr groups thousands', () {
      expect(formatPkr(12500), 'PKR 12,500');
      expect(formatPkr(0), 'PKR 0');
    });
    test('compact', () {
      expect(formatPkrCompact(12500), contains('12.5'));
    });
  });
}
