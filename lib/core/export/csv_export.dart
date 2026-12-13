import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';

/// CSV export helpers (Phase 3). [buildCsv] and the `*ToCsv` builders are
/// pure functions so they can be unit-tested without a platform channel;
/// [shareCsv] is the only platform-touching part.

/// Escapes one CSV field per RFC 4180: fields containing a comma, double
/// quote, CR or LF are wrapped in double quotes and inner quotes doubled.
String escapeCsvField(Object? value) {
  final text = value?.toString() ?? '';
  if (text.contains(',') ||
      text.contains('"') ||
      text.contains('\n') ||
      text.contains('\r')) {
    return '"${text.replaceAll('"', '""')}"';
  }
  return text;
}

/// Builds an RFC 4180 CSV document from [headers] and [rows], using CRLF
/// line endings. Values are stringified; null becomes an empty field.
String buildCsv(List<String> headers, List<List<Object?>> rows) {
  final lines = <String>[
    headers.map(escapeCsvField).join(','),
    for (final row in rows) row.map(escapeCsvField).join(','),
  ];
  return '${lines.join('\r\n')}\r\n';
}

/// `prefix_yyyyMMdd.csv` for today (or [date] when given).
String exportCsvFilename(String prefix, [DateTime? date]) {
  final d = date ?? DateTime.now();
  final stamp = '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';
  return '${prefix}_$stamp.csv';
}

String _dateOnly(DateTime? date) {
  if (date == null) return '';
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

String _amount(double value) => value.toStringAsFixed(2);

String studentsToCsv(List<Student> students) {
  return buildCsv(
    const [
      'Roll Number',
      'Full Name',
      'Father Name',
      'Grade / Department',
      'Hifz Student',
      'Guardian Phone',
      'Admission Date',
      'Status',
    ],
    [
      for (final s in students)
        [
          s.rollNumber,
          s.fullName,
          s.fatherName,
          s.gradeOrDepartment,
          s.isHifzStudent ? 'Yes' : 'No',
          s.guardianPhone,
          _dateOnly(s.admissionDate),
          s.isActive ? 'Active' : 'Inactive',
        ],
    ],
  );
}

String teachersToCsv(List<Teacher> teachers) {
  return buildCsv(
    const [
      'Employee ID',
      'Name',
      'Designation',
      'Department',
      'Phone',
      'Qualification',
      'Joining Date',
      'Status',
    ],
    [
      for (final t in teachers)
        [
          t.employeeId,
          t.name,
          t.designation,
          t.department,
          t.phone,
          t.qualification,
          _dateOnly(t.joiningDate),
          t.status,
        ],
    ],
  );
}

/// Fee vouchers with a Balance column. With [duesOnly] only vouchers that
/// still have money outstanding (balance > 0) are included — the dues list.
String feeVouchersToCsv(List<FeeVoucher> vouchers, {bool duesOnly = false}) {
  final rows = duesOnly
      ? vouchers.where((v) => v.remainingAmount > 0).toList()
      : vouchers;
  return buildCsv(
    const [
      'Student Name',
      'Roll Number',
      'Month',
      'Total Amount',
      'Discount',
      'Late Fine',
      'Payable Amount',
      'Paid Amount',
      'Balance',
      'Status',
      'Due Date',
      'Payment Date',
    ],
    [
      for (final v in rows)
        [
          v.studentName,
          v.rollNumber,
          v.month,
          _amount(v.totalAmount),
          _amount(v.discountAmount),
          _amount(v.lateFineAmount),
          _amount(v.payableAmount),
          _amount(v.paidAmount),
          _amount(v.remainingAmount),
          v.status.name,
          _dateOnly(v.dueDate),
          _dateOnly(v.paymentDate),
        ],
    ],
  );
}

String attendanceToCsv(List<AttendanceRecord> records) {
  return buildCsv(
    const [
      'Date',
      'Name',
      'Roll / Employee Number',
      'Type',
      'Department / Grade',
      'Status',
    ],
    [
      for (final r in records)
        [
          _dateOnly(r.date),
          r.name,
          r.rollOrEmployeeNumber,
          r.type,
          r.departmentOrGrade,
          r.status.name,
        ],
    ],
  );
}

String hifzRecordsToCsv(List<HifzRecord> records) {
  return buildCsv(
    const [
      'Student Name',
      'Roll Number',
      'Current Para',
      'Total Paras Completed',
      'Sabaq',
      'Sabqi',
      'Manzil',
      'Grade',
      'Record Date',
      'Completed Hafiz',
      'Completion Date',
      'Teacher Remarks',
    ],
    [
      for (final r in records)
        [
          r.studentName,
          r.rollNumber,
          r.currentPara,
          r.totalParasCompleted,
          r.sabaq,
          r.sabqi,
          r.manzil,
          r.grade.name,
          _dateOnly(r.recordDate),
          r.isCompletedHafiz ? 'Yes' : 'No',
          _dateOnly(r.completionDate),
          r.teacherRemarks,
        ],
    ],
  );
}

/// Shares [content] as a `.csv` file through the platform share sheet
/// (Android ACTION_SEND via share_plus), so it can go to WhatsApp, Drive,
/// email, etc. A UTF-8 BOM is prepended so Excel renders Urdu names
/// correctly instead of mojibake.
Future<void> shareCsv(String filename, String content) async {
  final bytes = Uint8List.fromList([
    0xEF, 0xBB, 0xBF, // UTF-8 BOM for Excel
    ...utf8.encode(content),
  ]);
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(bytes, name: filename, mimeType: 'text/csv'),
      ],
      fileNameOverrides: [filename],
      subject: filename,
    ),
  );
}
