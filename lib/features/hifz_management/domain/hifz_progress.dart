import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

/// Phase 6c Hifz depth pure logic: surah names for the sabaq picker,
/// target tracking, ghalti (mistake) trend, and sanad numbering.
/// Unit-tested; no backend involved.

/// The 114 surahs, "1. Al-Fatiha" style, for the sabaq dropdown.
/// Stored value is the full label so old free-text readers still make
/// sense of it.
const List<String> surahNames = [
  'Al-Fatiha',
  'Al-Baqarah',
  'Aal-e-Imran',
  'An-Nisa',
  'Al-Maida',
  'Al-Anam',
  'Al-Araf',
  'Al-Anfal',
  'At-Tauba',
  'Yunus',
  'Hud',
  'Yusuf',
  'Ar-Rad',
  'Ibrahim',
  'Al-Hijr',
  'An-Nahl',
  'Al-Isra',
  'Al-Kahf',
  'Maryam',
  'Ta-Ha',
  'Al-Anbiya',
  'Al-Hajj',
  'Al-Muminun',
  'An-Nur',
  'Al-Furqan',
  'Ash-Shuara',
  'An-Naml',
  'Al-Qasas',
  'Al-Ankabut',
  'Ar-Rum',
  'Luqman',
  'As-Sajdah',
  'Al-Ahzab',
  'Saba',
  'Fatir',
  'Ya-Sin',
  'As-Saffat',
  'Sad',
  'Az-Zumar',
  'Ghafir',
  'Fussilat',
  'Ash-Shura',
  'Az-Zukhruf',
  'Ad-Dukhan',
  'Al-Jasiyah',
  'Al-Ahqaf',
  'Muhammad',
  'Al-Fath',
  'Al-Hujurat',
  'Qaf',
  'Az-Zariyat',
  'At-Tur',
  'An-Najm',
  'Al-Qamar',
  'Ar-Rahman',
  'Al-Waqiah',
  'Al-Hadid',
  'Al-Mujadila',
  'Al-Hashr',
  'Al-Mumtahanah',
  'As-Saff',
  'Al-Jumuah',
  'Al-Munafiqun',
  'At-Taghabun',
  'At-Talaq',
  'At-Tahrim',
  'Al-Mulk',
  'Al-Qalam',
  'Al-Haqqah',
  'Al-Maarij',
  'Nuh',
  'Al-Jinn',
  'Al-Muzzammil',
  'Al-Muddassir',
  'Al-Qiyamah',
  'Al-Insan',
  'Al-Mursalat',
  'An-Naba',
  'An-Naziat',
  'Abasa',
  'At-Takwir',
  'Al-Infitar',
  'Al-Mutaffifin',
  'Al-Inshiqaq',
  'Al-Buruj',
  'At-Tariq',
  'Al-Ala',
  'Al-Ghashiyah',
  'Al-Fajr',
  'Al-Balad',
  'Ash-Shams',
  'Al-Lail',
  'Ad-Duha',
  'Ash-Sharh',
  'At-Tin',
  'Al-Alaq',
  'Al-Qadr',
  'Al-Bayyinah',
  'Az-Zalzalah',
  'Al-Adiyat',
  'Al-Qariah',
  'At-Takasur',
  'Al-Asr',
  'Al-Humazah',
  'Al-Fil',
  'Quraish',
  'Al-Maun',
  'Al-Kausar',
  'Al-Kafirun',
  'An-Nasr',
  'Al-Masad',
  'Al-Ikhlas',
  'Al-Falaq',
  'An-Nas',
];

/// Dropdown labels: "1. Al-Fatiha" .. "114. An-Nas".
List<String> get surahLabels => [
      for (var i = 0; i < surahNames.length; i++) '${i + 1}. ${surahNames[i]}',
    ];

/// Hifz component grade labels (stored as-is in sabaq_grade etc.).
const List<String> hifzComponentGrades = [
  'Mumtaz',
  'Jayyid Jiddan',
  'Jayyid',
  'Maqbool',
  'Daif',
];

/// Nazra levels: stored value -> display label.
const Map<String, String> nazraLevels = {
  'qaida': 'Qaida / قاعدہ',
  'nazra': 'Nazra / ناظرہ',
  'tajweed': 'Tajweed / تجوید',
};

/// Target status derived from the latest record that carries a
/// target (records are expected newest-first, as the datasource
/// returns them).
class HifzTargetStatus {
  final int currentPara;
  final int? targetPara;
  final DateTime? targetDate;

  /// Whole days from today until [targetDate]; negative when overdue,
  /// null when no target date.
  final int? daysRemaining;

  /// Paras still to go to reach [targetPara] (0 when reached/past).
  final int? parasRemaining;

  const HifzTargetStatus({
    required this.currentPara,
    this.targetPara,
    this.targetDate,
    this.daysRemaining,
    this.parasRemaining,
  });

  bool get hasTarget => targetPara != null || targetDate != null;
  bool get isOverdue => (daysRemaining ?? 0) < 0;
  bool get isReached => targetPara != null && currentPara >= targetPara!;
}

/// Computes target status from [recordsNewestFirst] as of [today]
/// (defaults to now). Current para comes from the newest record; the
/// target from the newest record that sets one.
HifzTargetStatus hifzTargetStatus(
  List<HifzRecord> recordsNewestFirst, {
  DateTime? today,
}) {
  if (recordsNewestFirst.isEmpty) {
    return const HifzTargetStatus(currentPara: 0);
  }
  final currentPara = recordsNewestFirst.first.currentPara;
  int? targetPara;
  DateTime? targetDate;
  for (final record in recordsNewestFirst) {
    targetPara ??= record.targetPara;
    targetDate ??= record.targetDate;
    if (targetPara != null && targetDate != null) break;
  }
  final now = today ?? DateTime.now();
  final todayOnly = DateTime(now.year, now.month, now.day);
  final daysRemaining = targetDate == null
      ? null
      : DateTime(targetDate.year, targetDate.month, targetDate.day)
          .difference(todayOnly)
          .inDays;
  final parasRemaining =
      targetPara == null ? null : (targetPara - currentPara).clamp(0, 30);
  return HifzTargetStatus(
    currentPara: currentPara,
    targetPara: targetPara,
    targetDate: targetDate,
    daysRemaining: daysRemaining,
    parasRemaining: parasRemaining,
  );
}

/// Ghalti (mistake-count) trend over recent records.
class GhaltiTrend {
  /// (recordDate, ghaltiCount) pairs, newest first, capped at the
  /// requested window. Only records with a count are included.
  final List<({DateTime date, int count})> entries;

  /// Mean ghalti over [entries]; null when empty.
  final double? average;

  /// 'improving' (recent half lower), 'worsening', 'steady', or null
  /// when there is not enough data (fewer than 4 entries).
  final String? direction;

  const GhaltiTrend({required this.entries, this.average, this.direction});
}

GhaltiTrend ghaltiTrend(List<HifzRecord> recordsNewestFirst,
    {int window = 10}) {
  final entries = <({DateTime date, int count})>[];
  for (final record in recordsNewestFirst) {
    final count = record.ghaltiCount;
    if (count == null) continue;
    entries.add((date: record.recordDate, count: count));
    if (entries.length >= window) break;
  }
  if (entries.isEmpty) {
    return const GhaltiTrend(entries: []);
  }
  final average =
      entries.fold<int>(0, (sum, e) => sum + e.count) / entries.length;
  String? direction;
  if (entries.length >= 4) {
    final half = entries.length ~/ 2;
    final recent = entries.take(half).toList();
    final older = entries.skip(half).toList();
    double mean(List<({DateTime date, int count})> list) =>
        list.fold<int>(0, (sum, e) => sum + e.count) / list.length;
    final diff = mean(recent) - mean(older);
    direction =
        diff <= -0.5 ? 'improving' : (diff >= 0.5 ? 'worsening' : 'steady');
  }
  return GhaltiTrend(entries: entries, average: average, direction: direction);
}

/// Latest nazra position from records (newest first), or null when no
/// record carries nazra data.
({String? level, int? para, int? page})? latestNazra(
    List<HifzRecord> recordsNewestFirst) {
  for (final record in recordsNewestFirst) {
    if (record.nazraLevel != null ||
        record.nazraPara != null ||
        record.nazraPage != null) {
      return (
        level: record.nazraLevel,
        para: record.nazraPara,
        page: record.nazraPage,
      );
    }
  }
  return null;
}

/// Auto sanad number suggestion: `SANAD-<year>-<roll>` with the roll
/// cleaned to alphanumerics/dashes. Editable in the completion dialog.
String suggestSanadNumber({
  required String rollNumber,
  required DateTime completedAt,
}) {
  final cleaned = rollNumber
      .trim()
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return 'SANAD-${completedAt.year}-${cleaned.isEmpty ? 'STUDENT' : cleaned}';
}

/// Validates structured Hifz entry numbers. Returns an error message
/// or null. All fields optional; ranges: para 1..30, ayah >= 1 with
/// from <= to, ghalti >= 0, nazra para 1..30, page >= 1.
String? validateHifzStructured({
  int? sabaqAyahFrom,
  int? sabaqAyahTo,
  int? sabqiPara,
  int? manzilPara,
  int? ghaltiCount,
  int? targetPara,
  int? nazraPara,
  int? nazraPage,
}) {
  bool badPara(int? v) => v != null && (v < 1 || v > 30);
  if (badPara(sabqiPara)) return 'Sabqi para must be 1-30 / سبقی پارہ 1-30';
  if (badPara(manzilPara)) return 'Manzil para must be 1-30 / منزل پارہ 1-30';
  if (badPara(targetPara)) return 'Target para must be 1-30 / ہدف پارہ 1-30';
  if (badPara(nazraPara)) return 'Nazra para must be 1-30 / ناظرہ پارہ 1-30';
  if (sabaqAyahFrom != null && sabaqAyahFrom < 1) {
    return 'Ayah from must be at least 1';
  }
  if (sabaqAyahTo != null && sabaqAyahTo < 1) {
    return 'Ayah to must be at least 1';
  }
  if (sabaqAyahFrom != null &&
      sabaqAyahTo != null &&
      sabaqAyahTo < sabaqAyahFrom) {
    return 'Ayah to cannot be before ayah from / آیات کی ترتیب درست کریں';
  }
  if (ghaltiCount != null && ghaltiCount < 0) {
    return 'Ghalti count cannot be negative / غلطیاں منفی نہیں ہو سکتیں';
  }
  if (nazraPage != null && nazraPage < 1) {
    return 'Nazra page must be at least 1';
  }
  return null;
}
