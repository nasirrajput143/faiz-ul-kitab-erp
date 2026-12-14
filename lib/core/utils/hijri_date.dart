import 'package:flutter/material.dart';

import '../i18n/i18n.dart';

/// Phase 7E: Hijri (Islamic) date conversion + label widget.
///
/// Algorithm: the arithmetic / tabular civil Islamic calendar
/// (30-year cycle with 11 leap years, months alternating 30/29 days,
/// civil epoch 1 Muharram 1 AH = Julian Day Number 1948440). This is
/// NOT the official Saudi Umm al-Qura table and NOT a moon-sighting
/// calendar: it is a fixed arithmetic approximation that usually agrees
/// with Umm al-Qura and can differ by ±1 day (occasionally more against
/// a local Pakistani moon sighting, e.g. Ramadan/Eid announcements).
/// It matches, for example, 1 Ramadan 1445 = 11 Mar 2024,
/// 1 Ramadan 1446 = 1 Mar 2025, 1 Shawwal 1445 (Eid al-Fitr) =
/// 10 Apr 2024 and 1 Muharram 1445 = 19 Jul 2023; it is one day behind
/// Umm al-Qura for 1 Muharram 1446/1447. Treat the displayed date as a
/// guide — religious observances follow the local announcement.
///
/// Western digits are kept in both languages (see app_language.dart).
class HijriDate {
  final int day;
  final int month; // 1..12
  final int year;

  const HijriDate(this.year, this.month, this.day);

  /// Julian Day Number of 1 Muharram 1 AH (civil epoch).
  static const int _epochJdn = 1948440;

  static const List<String> monthNamesUrdu = [
    'محرم الحرام',
    'صفر المظفر',
    'ربیع الاول',
    'ربیع الثانی',
    'جمادی الاول',
    'جمادی الثانی',
    'رجب المرجب',
    'شعبان المعظم',
    'رمضان المبارک',
    'شوال المکرم',
    'ذوالقعدہ',
    'ذوالحجہ',
  ];

  static const List<String> monthNamesEnglish = [
    'Muharram',
    'Safar',
    'Rabi al-Awwal',
    'Rabi al-Thani',
    'Jumada al-Awwal',
    'Jumada al-Thani',
    'Rajab',
    "Sha'ban",
    'Ramadan',
    'Shawwal',
    "Dhu al-Qa'dah",
    'Dhu al-Hijjah',
  ];

  String get monthNameUrdu => monthNamesUrdu[month - 1];
  String get monthNameEnglish => monthNamesEnglish[month - 1];

  /// e.g. `12 ربیع الاول 1447ھ`
  String formatUrdu() => '$day $monthNameUrdu $yearھ';

  /// e.g. `12 Rabi al-Awwal 1447 AH`
  String formatEnglish() => '$day $monthNameEnglish $year AH';

  String format(AppLanguage language) =>
      language == AppLanguage.ur ? formatUrdu() : formatEnglish();

  static bool isLeapYear(int hijriYear) => ((11 * hijriYear + 14) % 30) < 11;

  static int daysInMonth(int hijriYear, int hijriMonth) {
    if (hijriMonth == 12) return isLeapYear(hijriYear) ? 30 : 29;
    return hijriMonth.isOdd ? 30 : 29;
  }

  static int daysInYear(int hijriYear) => isLeapYear(hijriYear) ? 355 : 354;

  /// Days from the civil epoch to 1 Muharram of [hijriYear].
  static int _daysBeforeYear(int hijriYear) =>
      (hijriYear - 1) * 354 + (3 + 11 * hijriYear) ~/ 30;

  /// Days from 1 Muharram to the 1st of [hijriMonth] in the same year.
  static int _daysBeforeMonth(int hijriMonth) =>
      ((hijriMonth - 1) * 59 + 1) ~/ 2;

  /// Gregorian -> Hijri. Only the calendar date of [date] is used.
  factory HijriDate.fromGregorian(DateTime date) {
    final days = _gregorianToJdn(date.year, date.month, date.day) - _epochJdn;
    var year = (30 * days + 10646) ~/ 10631;
    if (year < 1) year = 1;
    while (_daysBeforeYear(year + 1) <= days) {
      year++;
    }
    while (_daysBeforeYear(year) > days) {
      year--;
    }
    final dayOfYear = days - _daysBeforeYear(year); // 0-based
    var month = 1;
    while (month < 12 && _daysBeforeMonth(month + 1) <= dayOfYear) {
      month++;
    }
    final day = dayOfYear - _daysBeforeMonth(month) + 1;
    return HijriDate(year, month, day);
  }

  /// Hijri -> Gregorian (UTC midnight; format with the helpers below).
  DateTime toGregorian() {
    final jdn =
        _epochJdn + _daysBeforeYear(year) + _daysBeforeMonth(month) + (day - 1);
    return _jdnToGregorian(jdn);
  }

  static int _gregorianToJdn(int y, int m, int d) {
    final a = (14 - m) ~/ 12;
    final y2 = y + 4800 - a;
    final m2 = m + 12 * a - 3;
    return d +
        (153 * m2 + 2) ~/ 5 +
        365 * y2 +
        y2 ~/ 4 -
        y2 ~/ 100 +
        y2 ~/ 400 -
        32045;
  }

  static DateTime _jdnToGregorian(int jdn) {
    // Fliegel–Van Flandern.
    var l = jdn + 68569;
    final n = (4 * l) ~/ 146097;
    l = l - (146097 * n + 3) ~/ 4;
    final i = (4000 * (l + 1)) ~/ 1461001;
    l = l - (1461 * i) ~/ 4 + 31;
    final j = (80 * l) ~/ 2447;
    final d = l - (2447 * j) ~/ 80;
    l = j ~/ 11;
    final m = j + 2 - 12 * l;
    final y = 100 * (n - 49) + i + l;
    return DateTime.utc(y, m, d);
  }

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => 'HijriDate($year-$month-$day)';
}

/// `14 December 2026` / Urdu month names when [language] is Urdu.
/// (No intl package in the project, so month names live here.)
String formatGregorianDate(DateTime date, AppLanguage language) {
  const en = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  const ur = [
    'جنوری',
    'فروری',
    'مارچ',
    'اپریل',
    'مئی',
    'جون',
    'جولائی',
    'اگست',
    'ستمبر',
    'اکتوبر',
    'نومبر',
    'دسمبر',
  ];
  final month =
      language == AppLanguage.ur ? ur[date.month - 1] : en[date.month - 1];
  return '${date.day} $month ${date.year}';
}

/// Gregorian + Hijri date label, e.g.
/// `14 December 2026 • 4 Rajab 1448 AH` or, in Urdu,
/// `14 دسمبر 2026 • 4 رجب المرجب 1448ھ`.
///
/// Exported for the coordinator / calendar worker:
///   const HijriDateLabel()                 // today
///   HijriDateLabel(date: someDate, style: ...)
/// Reads the current language from LanguageScope (English fallback).
class HijriDateLabel extends StatelessWidget {
  final DateTime? date;
  final TextStyle? style;
  final bool showGregorian;

  const HijriDateLabel({
    super.key,
    this.date,
    this.style,
    this.showGregorian = true,
  });

  @override
  Widget build(BuildContext context) {
    final language = context.language;
    final d = date ?? DateTime.now();
    final hijri = HijriDate.fromGregorian(d).format(language);
    final text =
        showGregorian ? '${formatGregorianDate(d, language)} • $hijri' : hijri;
    return Text(text, style: style);
  }
}
