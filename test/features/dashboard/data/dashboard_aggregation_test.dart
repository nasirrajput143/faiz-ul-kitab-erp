import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/dashboard/data/dashboard_aggregation.dart';

void main() {
  final now = DateTime(2026, 12, 13);

  test('empty tables produce honest zero stats and empty lists', () {
    final stats = aggregateDashboardStats(
      students: const [],
      teachers: const [],
      attendanceToday: const [],
      feeVouchers: const [],
      hifzRecords: const [],
      noticeTitles: const [],
      now: now,
    );

    expect(stats.totalStudents, equals(0));
    expect(stats.totalStaff, equals(0));
    expect(stats.studentAttendancePercentage, equals(0));
    expect(stats.staffAttendancePercentage, equals(0));
    expect(stats.monthlyFeeCollected, equals(0));
    expect(stats.outstandingFees, equals(0));
    expect(stats.hifzStudentsCount, equals(0));
    expect(stats.hifzCompletionsThisMonth, equals(0));
    expect(stats.recentActivities, isEmpty);
    expect(stats.notices, isEmpty);
  });

  test('aggregates counts, percentages, fees and hifz from raw rows', () {
    final stats = aggregateDashboardStats(
      students: const [
        {
          'full_name': 'Ahmed',
          'grade_or_department': 'Hifz Dept',
          'is_hifz_student': true,
          'is_active': true,
          'admission_date': '2026-12-10',
        },
        {
          'full_name': 'Bilal',
          'grade_or_department': 'Grade 5',
          'is_hifz_student': false,
          'is_active': true,
          'admission_date': '2026-12-01',
        },
        {
          'full_name': 'Left Student',
          'grade_or_department': 'Grade 6',
          'is_hifz_student': true,
          'is_active': false,
          'admission_date': '2026-12-11',
        },
        {
          'full_name': 'Usman',
          'grade_or_department': 'Hifz Dept',
          'is_hifz_student': true,
          'is_active': true,
          'admission_date': null,
        },
      ],
      teachers: const [
        {'status': 'Active'},
        {'status': 'active'},
        {'status': 'On Leave'},
        {'status': null},
      ],
      attendanceToday: const [
        {'type': 'student', 'status': 'present', 'date': '2026-12-13'},
        {'type': 'student', 'status': 'absent', 'date': '2026-12-13'},
        {'type': 'student', 'status': 'late', 'date': '2026-12-13'},
        {'type': 'staff', 'status': 'present', 'date': '2026-12-13'},
        {'type': 'staff', 'status': 'leave', 'date': '2026-12-13'},
        // Yesterday's row must not count towards today's percentage.
        {'type': 'student', 'status': 'present', 'date': '2026-12-12'},
      ],
      feeVouchers: const [
        {
          'student_name': 'Ahmed',
          'roll_number': '101',
          'total_amount': 5000,
          'paid_amount': 5000,
          'payment_date': '2026-12-05',
        },
        {
          'student_name': 'Bilal',
          'roll_number': '102',
          'total_amount': 5000,
          'paid_amount': 2000,
          'payment_date': '2026-11-05',
        },
        {
          'student_name': 'Usman',
          'roll_number': '103',
          'total_amount': 3000,
          'paid_amount': 0,
          'payment_date': null,
        },
      ],
      hifzRecords: const [
        {
          'student_id': 's1',
          'student_name': 'Ahmed',
          'current_para': 30,
          'record_date': '2026-12-02',
        },
        {
          // Same student again: completion counted once.
          'student_id': 's1',
          'student_name': 'Ahmed',
          'current_para': 30,
          'record_date': '2026-12-09',
        },
        {
          // Completed last month: not a this-month completion.
          'student_id': 's2',
          'student_name': 'Bilal',
          'current_para': 30,
          'record_date': '2026-11-20',
        },
        {
          'student_id': 's3',
          'student_name': 'Usman',
          'current_para': 12,
          'record_date': '2026-12-12',
        },
      ],
      noticeTitles: const ['Exam schedule announced'],
      now: now,
    );

    expect(stats.totalStudents, equals(3));
    expect(stats.totalStaff, equals(3));
    expect(stats.studentAttendancePercentage, closeTo(100 / 3, 0.001));
    expect(stats.staffAttendancePercentage, equals(50));
    expect(stats.monthlyFeeCollected, equals(5000));
    expect(stats.outstandingFees, equals(6000));
    expect(stats.hifzStudentsCount, equals(2));
    expect(stats.hifzCompletionsThisMonth, equals(1));
    expect(stats.notices, equals(['Exam schedule announced']));

    expect(stats.recentActivities.length, equals(5));
    expect(stats.recentActivities.first,
        equals('Hifz progress recorded: Usman (Para 12)'));
    expect(
        stats.recentActivities, contains('New admission: Ahmed (Hifz Dept)'));
    expect(stats.recentActivities,
        contains('Fee payment received: Ahmed (Roll #101) — Rs. 5000'));
  });

  test('null is_active counts as active; grade-text hifz counts', () {
    final stats = aggregateDashboardStats(
      students: const [
        {
          'full_name': 'huzaifa',
          'grade_or_department': 'hifz',
          'is_hifz_student': null,
          'is_active': null,
          'admission_date': '2026-12-13',
        },
        {
          'full_name': 'Maryam',
          'grade_or_department': 'حفظ',
          'is_hifz_student': false,
          'is_active': true,
          'admission_date': '2026-12-12',
        },
        {
          'full_name': 'Inactive Hifz',
          'grade_or_department': 'Hifz Dept',
          'is_hifz_student': true,
          'is_active': false,
          'admission_date': '2026-12-11',
        },
      ],
      teachers: const [],
      attendanceToday: const [],
      feeVouchers: const [],
      hifzRecords: const [],
      noticeTitles: const [],
      now: now,
      pendingLeaveCount: 4,
    );

    expect(stats.totalStudents, equals(2));
    expect(stats.hifzStudentsCount, equals(2));
    expect(stats.pendingLeaveCount, equals(4));
    expect(stats.recentActivities, contains('New admission: huzaifa (hifz)'));
  });
}
