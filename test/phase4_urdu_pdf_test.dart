import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:faiz_ul_kitab/core/export/arabic_text.dart';
import 'package:faiz_ul_kitab/core/export/fee_receipt_pdf.dart';
import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/core/export/report_card_pdf.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

InstitutionSettings _urduInstitution() {
  return const InstitutionSettings(
    institutionName: 'مدرسہ فیض الکتاب',
    address: 'مین روڈ، لاہور',
    contactPhone: '0300-1234567',
    email: 'info@example.com',
    academicYear: '1447-1448 AH',
    isDarkMode: false,
    language: 'Urdu / English',
    autoBackupEnabled: false,
  );
}

void _expectPdf(List<int> bytes) {
  expect(bytes, isNotEmpty);
  expect(ascii.decode(bytes.take(4).toList()), '%PDF');
}

void main() {
  // Needed so rootBundle can load the bundled Amiri font assets.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Arabic shaping for PDF', () {
    test('Latin text is unchanged', () {
      expect(shapeArabicForPdf('Faiz-ul-Kitab 2026'), 'Faiz-ul-Kitab 2026');
      expect(containsArabicScript('Faiz-ul-Kitab'), isFalse);
      expect(containsArabicScript('فیض'), isTrue);
    });

    test('Urdu word becomes joined presentation forms in visual order', () {
      // مدرسہ = م(initial) د(final) ر(isolated) س(initial) ہ(final),
      // reversed for left-to-right drawing.
      expect(
        shapeArabicForPdf('مدرسہ').runes.toList(),
        [0xFBA7, 0xFEB3, 0xFEAD, 0xFEAA, 0xFEE3],
      );
      // فیض = ف(initial) ی(medial) ض(final), reversed.
      expect(
        shapeArabicForPdf('فیض').runes.toList(),
        [0xFEBE, 0xFBFF, 0xFED3],
      );
    });

    test('lam-alef ligature is used', () {
      expect(shapeArabicForPdf('لا').runes.toList(), [0xFEFB]);
      // السلام: the لا inside joins to the preceding س -> final ligature.
      expect(shapeArabicForPdf('السلام').runes, contains(0xFEFC));
    });

    test('Urdu-specific letters shape to presentation forms', () {
      // ٹ پ چ ڈ ڑ ژ گ ں ھ ے all have presentation forms in Amiri.
      for (final word in ['ٹھیک', 'پاکستان', 'چاند', 'بڑا', 'گاؤں', 'لڑکے']) {
        final shaped = shapeArabicForPdf(word);
        expect(shaped.runes.length, word.runes.length, reason: word);
        for (final rune in shaped.runes) {
          expect(
            (rune >= 0xFB50 && rune <= 0xFDFF) ||
                (rune >= 0xFE70 && rune <= 0xFEFF),
            isTrue,
            reason: '$word -> U+${rune.toRadixString(16)}',
          );
        }
      }
    });

    test('RTL paragraph reverses word order, mixed keeps Latin order', () {
      final urdu = shapeArabicForPdf('فیض الکتاب');
      // Visual order: الکتاب (shaped) first, then فیض (shaped).
      expect(urdu.endsWith(shapeArabicForPdf('فیض')), isTrue);
      expect(urdu.startsWith(shapeArabicForPdf('الکتاب')), isTrue);

      final mixed = shapeArabicForPdf('Faiz فیض');
      expect(mixed.startsWith('Faiz '), isTrue);
      expect(mixed.endsWith(shapeArabicForPdf('فیض')), isTrue);
    });
  });

  group('Urdu PDF export', () {
    test('bundled Amiri fonts load from assets', () async {
      final fonts = await loadPdfFonts();
      expect(fonts.hasUrdu, isTrue);
      expect(fonts.urduBold, isNotNull);
    });

    test('fee receipt with Urdu institution/student embeds the font', () async {
      final bytes = await buildFeeReceiptPdf(
        FeeVoucher(
          id: '1a2b3c4d-1111-2222-3333-444455556666',
          studentId: 'student-1',
          studentName: 'محمد علی رضا',
          rollNumber: 'FK-2026-001',
          month: 'December 2026',
          totalAmount: 5000,
          paidAmount: 5000,
          status: FeeStatus.paid,
          dueDate: DateTime(2026, 12, 10),
          paymentDate: DateTime(2026, 12, 5),
        ),
        _urduInstitution(),
      );
      _expectPdf(bytes);
      // A Latin-only receipt is a few KB; the subset-embedded Amiri
      // Regular+Bold makes the Urdu one far larger, proving the font
      // is inside.
      expect(bytes.length, greaterThan(8000));
    });

    test('report card with Urdu names, subjects and remarks', () async {
      final bytes = await buildReportCardPdf(
        const ReportCardStudent(
          name: 'محمد علی رضا',
          rollNumber: 'FK-2026-001',
          department: 'درس نظامی',
        ),
        [
          ExamResultModel(
            id: 'res-1',
            studentId: 'student-1',
            studentName: 'محمد علی رضا',
            rollNumber: 'FK-2026-001',
            examTitle: 'امتحان ششماہی',
            department: 'درس نظامی',
            subject: 'قرآن مجید',
            totalMarks: 100,
            obtainedMarks: 95,
            percentage: 95,
            grade: 'A+',
            teacherRemarks: 'بہت اچھی کارکردگی، ماشاء اللہ',
            examDate: DateTime(2026, 12, 1),
          ),
        ],
        _urduInstitution(),
      );
      _expectPdf(bytes);
      expect(bytes.length, greaterThan(8000));
    });
  });
}
