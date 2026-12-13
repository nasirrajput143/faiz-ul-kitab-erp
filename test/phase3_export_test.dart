import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:faiz_ul_kitab/core/export/csv_export.dart';
import 'package:faiz_ul_kitab/core/export/fee_receipt_pdf.dart';
import 'package:faiz_ul_kitab/core/export/pdf_common.dart';
import 'package:faiz_ul_kitab/core/export/report_card_pdf.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';

InstitutionSettings _institution({String name = 'Faiz-ul-Kitab Madrasa'}) {
  return InstitutionSettings(
    institutionName: name,
    address: 'Main Road, Lahore',
    contactPhone: '0300-1234567',
    email: 'info@example.com',
    academicYear: '1447-1448 AH',
    isDarkMode: false,
    language: 'Urdu / English',
    autoBackupEnabled: false,
  );
}

FeeVoucher _voucher({
  String id = '1a2b3c4d-1111-2222-3333-444455556666',
  String studentName = 'Muhammad Ali',
  double total = 5000,
  double paid = 5000,
  FeeStatus status = FeeStatus.paid,
}) {
  return FeeVoucher(
    id: id,
    studentId: 'student-1',
    studentName: studentName,
    rollNumber: 'FK-2026-001',
    month: 'December 2026',
    totalAmount: total,
    paidAmount: paid,
    status: status,
    dueDate: DateTime(2026, 12, 10),
    paymentDate: DateTime(2026, 12, 5),
  );
}

ExamResultModel _result(String subject, double total, double obtained) {
  final pct = total > 0 ? obtained / total * 100 : 0.0;
  return ExamResultModel(
    id: 'res-$subject',
    studentId: 'student-1',
    studentName: 'Muhammad Ali',
    rollNumber: 'FK-2026-001',
    examTitle: 'First Term',
    department: 'Dars-e-Nizami',
    subject: subject,
    totalMarks: total,
    obtainedMarks: obtained,
    percentage: pct,
    grade: pct >= 80 ? 'A' : 'B',
    teacherRemarks: 'Good progress',
    examDate: DateTime(2026, 12, 1),
  );
}

void _expectPdf(List<int> bytes) {
  expect(bytes, isNotEmpty);
  expect(ascii.decode(bytes.take(4).toList()), '%PDF');
}

void main() {
  // Needed so rootBundle can load the bundled Amiri font assets.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('fee receipt PDF', () {
    test('builds a non-empty PDF with %PDF header', () async {
      final bytes = await buildFeeReceiptPdf(_voucher(), _institution());
      _expectPdf(bytes);
    });

    test('Urdu institution and student names do not crash', () async {
      final bytes = await buildFeeReceiptPdf(
        _voucher(studentName: 'محمد علی'),
        _institution(name: 'مدرسہ فیض الکتاب'),
      );
      _expectPdf(bytes);
    });

    test('partial payment voucher builds', () async {
      final bytes = await buildFeeReceiptPdf(
        _voucher(paid: 2000, status: FeeStatus.partial),
        _institution(),
      );
      _expectPdf(bytes);
    });
  });

  group('report card PDF', () {
    test('builds a non-empty PDF with %PDF header', () async {
      final bytes = await buildReportCardPdf(
        const ReportCardStudent(
          name: 'Muhammad Ali',
          rollNumber: 'FK-2026-001',
          department: 'Dars-e-Nizami',
        ),
        [_result('Quran', 100, 95), _result('Fiqh', 100, 82)],
        _institution(),
      );
      _expectPdf(bytes);
    });

    test('Urdu names and empty results do not crash', () async {
      final bytes = await buildReportCardPdf(
        const ReportCardStudent(name: 'محمد علی', rollNumber: 'FK-2026-001'),
        const [],
        _institution(name: 'مدرسہ فیض الکتاب'),
      );
      _expectPdf(bytes);
    });

    test('overall percentage and grade are computed from marks', () {
      final results = [_result('Quran', 100, 90), _result('Fiqh', 50, 30)];
      expect(reportCardOverallPercentage(results), closeTo(80.0, 0.001));
      expect(reportCardGrade(80), 'A');
      expect(reportCardGrade(49), 'F');
      expect(reportCardOverallPercentage(const []), 0);
    });
  });

  group('sanitizePdfText', () {
    test('keeps Latin and Urdu, strips unsupported, fallback when empty', () {
      // Urdu now passes through (Amiri font is embedded in the PDFs).
      expect(sanitizePdfText('Faiz-ul-Kitab مدرسہ'), 'Faiz-ul-Kitab مدرسہ');
      expect(sanitizePdfText('مدرسہ', fallback: 'Faiz-ul-Kitab'), 'مدرسہ');
      // Latin-only path (PDF metadata / missing font) still strips Urdu.
      expect(
          sanitizePdfText('مدرسہ',
              fallback: 'Faiz-ul-Kitab', allowArabic: false),
          'Faiz-ul-Kitab');
      expect(sanitizePdfText('مدرسہ', allowArabic: false), '-');
      expect(sanitizePdfText(null), '-');
      expect(sanitizePdfText('  A  •  B  '), 'A - B');
      expect(sanitizePdfText('Ali 🎓'), 'Ali');
    });

    test('short receipt number and money formatting', () {
      expect(shortReceiptNumber('1a2b3c4d-1111-2222'), 'RCPT-1A2B3C4D');
      expect(shortReceiptNumber(''), 'RCPT-UNKNOWN');
      expect(formatPdfMoney(12500), 'PKR 12,500');
      expect(formatPdfMoney(12500.5), 'PKR 12,500.50');
      expect(formatPdfMoney(0), 'PKR 0');
    });
  });

  group('CSV building', () {
    test('escapes commas, quotes and newlines per RFC 4180', () {
      final csv = buildCsv(
        ['Name', 'Note'],
        [
          ['Ali, Muhammad', 'He said "yes"'],
          ['Line1\nLine2', null],
          ['plain', 42],
        ],
      );
      expect(
        csv,
        'Name,Note\r\n'
        '"Ali, Muhammad","He said ""yes"""\r\n'
        '"Line1\nLine2",\r\n'
        'plain,42\r\n',
      );
    });

    test('escapeCsvField leaves plain values untouched', () {
      expect(escapeCsvField('abc'), 'abc');
      expect(escapeCsvField(''), '');
      expect(escapeCsvField(null), '');
      expect(escapeCsvField('a\rb'), '"a\rb"');
    });

    test('fee vouchers CSV carries balance; duesOnly filters paid rows', () {
      final vouchers = [
        _voucher(),
        _voucher(
          id: 'voucher-2',
          studentName: 'Ahmed Raza',
          total: 5000,
          paid: 2000,
          status: FeeStatus.partial,
        ),
      ];

      final all = feeVouchersToCsv(vouchers);
      expect(all, contains('Balance'));
      expect(all, contains('Muhammad Ali'));
      expect(all, contains('3000.00')); // Ahmed's balance
      expect(all, contains('0.00')); // Ali fully paid

      final dues = feeVouchersToCsv(vouchers, duesOnly: true);
      expect(dues, contains('Ahmed Raza'));
      expect(dues, contains('3000.00'));
      expect(dues, isNot(contains('Muhammad Ali')));
    });

    test('students CSV escapes names with commas', () {
      final csv = studentsToCsv([
        Student(
          id: 's1',
          rollNumber: 'FK-2026-001',
          fullName: 'Ali, Muhammad',
          fatherName: 'Father "Senior"',
          gradeOrDepartment: 'Hifz',
          isHifzStudent: true,
          guardianPhone: '0300-1234567',
          admissionDate: DateTime(2026, 1, 15),
        ),
      ]);
      expect(csv, contains('"Ali, Muhammad"'));
      expect(csv, contains('"Father ""Senior"""'));
      expect(csv, contains('2026-01-15'));
      expect(csv, contains('Active'));
    });

    test('export filename carries the date', () {
      expect(exportCsvFilename('students', DateTime(2026, 12, 14)),
          'students_20261214.csv');
    });
  });
}
