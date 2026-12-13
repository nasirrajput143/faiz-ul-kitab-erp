import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';

/// Pure Phase 6b finance math: concessions, bulk generation planning,
/// late fines, dues ageing and payment-reversal recompute.
/// No Flutter/Supabase imports — unit-tested directly
/// (test/phase6b_finance_test.dart).

/// Rounds money to whole rupees (fees/fines are never paisa-level;
/// percent concessions can produce fractions).
double roundMoney(double value) => value.roundToDouble();

/// Discount produced by ONE concession on [grossAmount].
/// Percent is clamped to 0..100, fixed to >= 0, result capped at the
/// gross fee so a voucher can never go negative from concessions.
double concessionDiscount({
  required double grossAmount,
  required ConcessionMode mode,
  required double value,
}) {
  if (grossAmount <= 0) return 0;
  final raw = switch (mode) {
    ConcessionMode.percent => grossAmount * (value.clamp(0, 100) / 100),
    ConcessionMode.fixed => value < 0 ? 0.0 : value,
  };
  final capped = raw > grossAmount ? grossAmount : raw;
  return roundMoney(capped);
}

/// Total discount from all active concessions for a student. They
/// stack additively (each percent of the gross, not compounding) and
/// the total is capped at the gross fee.
double totalConcessionDiscount(
  double grossAmount,
  Iterable<StudentConcession> concessions,
) {
  if (grossAmount <= 0) return 0;
  var total = 0.0;
  for (final concession in concessions) {
    if (!concession.isActive) continue;
    total += concessionDiscount(
      grossAmount: grossAmount,
      mode: concession.mode,
      value: concession.value,
    );
  }
  return total > grossAmount ? grossAmount : roundMoney(total);
}

/// Human reason stored on a generated voucher's discount_reason.
String concessionReasonLabel(Iterable<StudentConcession> concessions) {
  final parts = [
    for (final c in concessions)
      if (c.isActive)
        '${c.type.label.split(' /').first} ${c.valueLabel}'
            '${c.reason.trim().isEmpty ? '' : ' (${c.reason.trim()})'}',
  ];
  return parts.join('; ');
}

/// Monthly amount for a structure: when fee heads are given their sum
/// IS the monthly amount; otherwise the entered monthly amount.
double resolveMonthlyAmount({
  required double monthlyAmount,
  required List<AmountRow> heads,
}) {
  final activeHeads = heads.where((h) => h.amount > 0).toList();
  if (activeHeads.isEmpty) return monthlyAmount < 0 ? 0 : monthlyAmount;
  return roundMoney(activeHeads.fold<double>(0, (sum, h) => sum + h.amount));
}

/// Finds the active structure for a student: class-id match wins,
/// then class-name/grade-text match (case-/space-insensitive).
/// [academicYear] when given prefers that year's structure, falling
/// back to a year-less one. Returns null when nothing matches (the
/// caller then uses its manual fallback amount).
FeeStructure? structureForStudent({
  required List<FeeStructure> structures,
  String? classId,
  String gradeText = '',
  String academicYear = '',
}) {
  final active = structures.where((s) => s.isActive).toList();
  bool yearOk(FeeStructure s) =>
      academicYear.trim().isEmpty ||
      s.academicYear.trim().isEmpty ||
      s.academicYear.trim().toLowerCase() == academicYear.trim().toLowerCase();
  int yearRank(FeeStructure s) =>
      s.academicYear.trim().toLowerCase() == academicYear.trim().toLowerCase()
          ? 0
          : 1;

  FeeStructure? best(bool Function(FeeStructure) matches) {
    final candidates = active.where((s) => matches(s) && yearOk(s)).toList()
      ..sort((a, b) => yearRank(a).compareTo(yearRank(b)));
    return candidates.isEmpty ? null : candidates.first;
  }

  if (classId != null && classId.isNotEmpty) {
    final byId = best((s) => s.classId == classId);
    if (byId != null) return byId;
  }
  final grade = gradeText.trim().toLowerCase();
  if (grade.isNotEmpty) {
    return best((s) => s.className.trim().toLowerCase() == grade);
  }
  return null;
}

/// One student considered for bulk monthly generation.
class GenerationCandidate extends Equatable {
  final String studentId;
  final String studentName;
  final String rollNumber;
  final String? classId;
  final String gradeText;

  const GenerationCandidate({
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    this.classId,
    this.gradeText = '',
  });

  @override
  List<Object?> get props =>
      [studentId, studentName, rollNumber, classId, gradeText];
}

/// One voucher the bulk generator will create.
class PlannedVoucher extends Equatable {
  final GenerationCandidate student;
  final double grossAmount;
  final double discountAmount;
  final String discountReason;
  final String? classId;

  const PlannedVoucher({
    required this.student,
    required this.grossAmount,
    this.discountAmount = 0,
    this.discountReason = '',
    this.classId,
  });

  double get payableAmount => grossAmount - discountAmount;

  @override
  List<Object?> get props =>
      [student, grossAmount, discountAmount, discountReason, classId];
}

class GenerationPlan extends Equatable {
  final List<PlannedVoucher> toCreate;

  /// Students skipped because a voucher for this month already exists.
  final List<GenerationCandidate> skippedDuplicates;

  /// Students skipped because no amount could be determined
  /// (no structure and no manual fallback, or amount <= 0).
  final List<GenerationCandidate> skippedNoAmount;

  const GenerationPlan({
    this.toCreate = const [],
    this.skippedDuplicates = const [],
    this.skippedNoAmount = const [],
  });

  double get totalPayable =>
      toCreate.fold<double>(0, (sum, v) => sum + v.payableAmount);
  double get totalDiscount =>
      toCreate.fold<double>(0, (sum, v) => sum + v.discountAmount);

  @override
  List<Object?> get props => [toCreate, skippedDuplicates, skippedNoAmount];
}

/// Normalised month key: 'December 2026' == ' december  2026 '.
String monthKey(String month) =>
    month.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Plans bulk monthly generation (pure; the datasource executes it).
///
/// Duplicate rule: a student is skipped when [existingVoucherKeys]
/// contains their student id OR roll number for the same month —
/// keys are `id:<studentId>|<monthKey>` / `roll:<rollKey>|<monthKey>`
/// (see [existingVoucherKey]). Checking roll as well as id catches
/// legacy vouchers created by hand without a student link.
/// The same student appearing twice in [candidates] is also
/// de-duplicated (second occurrence counts as a duplicate skip).
GenerationPlan planBulkGeneration({
  required List<GenerationCandidate> candidates,
  required String month,
  required Set<String> existingVoucherKeys,
  required List<FeeStructure> structures,
  required Map<String, List<StudentConcession>> concessionsByStudentId,
  double? manualFallbackAmount,
  String academicYear = '',
}) {
  final key = monthKey(month);
  final seenStudents = <String>{};
  final toCreate = <PlannedVoucher>[];
  final skippedDuplicates = <GenerationCandidate>[];
  final skippedNoAmount = <GenerationCandidate>[];

  for (final candidate in candidates) {
    final identity = candidate.studentId.isNotEmpty
        ? 'id:${candidate.studentId}'
        : 'roll:${candidate.rollNumber.trim().toLowerCase()}';
    final isDuplicate = !seenStudents.add(identity) ||
        existingVoucherKeys.contains('$identity|$key') ||
        (candidate.rollNumber.trim().isNotEmpty &&
            existingVoucherKeys.contains(
                'roll:${candidate.rollNumber.trim().toLowerCase()}|$key'));
    if (isDuplicate) {
      skippedDuplicates.add(candidate);
      continue;
    }

    final structure = structureForStudent(
      structures: structures,
      classId: candidate.classId,
      gradeText: candidate.gradeText,
      academicYear: academicYear,
    );
    final gross = structure?.monthlyAmount ?? manualFallbackAmount ?? 0;
    if (gross <= 0) {
      skippedNoAmount.add(candidate);
      continue;
    }

    final concessions = concessionsByStudentId[candidate.studentId] ?? const [];
    final discount = totalConcessionDiscount(gross, concessions);
    toCreate.add(PlannedVoucher(
      student: candidate,
      grossAmount: roundMoney(gross),
      discountAmount: discount,
      discountReason: discount > 0 ? concessionReasonLabel(concessions) : '',
      classId: structure?.classId ?? candidate.classId,
    ));
  }

  return GenerationPlan(
    toCreate: toCreate,
    skippedDuplicates: skippedDuplicates,
    skippedNoAmount: skippedNoAmount,
  );
}

/// Builds the duplicate-check key set from existing vouchers.
Set<String> existingVoucherKeys(Iterable<FeeVoucher> vouchers) {
  final keys = <String>{};
  for (final voucher in vouchers) {
    final key = monthKey(voucher.month);
    if (voucher.studentId.trim().isNotEmpty) {
      keys.add('id:${voucher.studentId.trim()}|$key');
    }
    if (voucher.rollNumber.trim().isNotEmpty) {
      keys.add('roll:${voucher.rollNumber.trim().toLowerCase()}|$key');
    }
  }
  return keys;
}

// ---------------------------------------------------------------------------
// Late fine
// ---------------------------------------------------------------------------

/// Whole days [voucher] is past its due date on [today] (date-only;
/// 0 when due today or in the future).
int daysOverdue(FeeVoucher voucher, DateTime today) {
  final due = DateTime(
      voucher.dueDate.year, voucher.dueDate.month, voucher.dueDate.day);
  final now = DateTime(today.year, today.month, today.day);
  final days = now.difference(due).inDays;
  return days > 0 ? days : 0;
}

/// Fine that SHOULD apply to [voucher] today under [settings]:
/// the configured flat amount when enabled, the voucher still has a
/// balance, and it is overdue beyond the grace days. 0 otherwise.
/// This is only a suggestion — staff apply/waive per voucher.
double lateFineDue({
  required FeeVoucher voucher,
  required LateFineSettings settings,
  required DateTime today,
}) {
  if (!settings.enabled || settings.amount <= 0) return 0;
  if (voucher.remainingAmount <= 0) return 0;
  if (daysOverdue(voucher, today) <= settings.graceDays) return 0;
  return roundMoney(settings.amount);
}

/// True when a fine is due but not yet applied to the voucher.
bool fineNeedsApplying({
  required FeeVoucher voucher,
  required LateFineSettings settings,
  required DateTime today,
}) =>
    lateFineDue(voucher: voucher, settings: settings, today: today) > 0 &&
    voucher.lateFineAmount <= 0;

// ---------------------------------------------------------------------------
// Dues ageing
// ---------------------------------------------------------------------------

enum AgeingBucket { current, days1To30, days31To60, days60Plus }

extension AgeingBucketLabel on AgeingBucket {
  String get label => switch (this) {
        AgeingBucket.current => 'Current / موجودہ',
        AgeingBucket.days1To30 => '1-30 days overdue',
        AgeingBucket.days31To60 => '31-60 days overdue',
        AgeingBucket.days60Plus => '60+ days overdue',
      };
}

AgeingBucket ageingBucketFor(int overdueDays) {
  if (overdueDays <= 0) return AgeingBucket.current;
  if (overdueDays <= 30) return AgeingBucket.days1To30;
  if (overdueDays <= 60) return AgeingBucket.days31To60;
  return AgeingBucket.days60Plus;
}

/// One student's total dues across vouchers, split by bucket.
class StudentDues extends Equatable {
  final String studentId;
  final String studentName;
  final String rollNumber;
  final List<FeeVoucher> vouchers;
  final Map<AgeingBucket, double> byBucket;

  const StudentDues({
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    required this.vouchers,
    required this.byBucket,
  });

  double get totalDue => byBucket.values.fold<double>(0, (sum, v) => sum + v);

  /// Oldest overdue days among the student's vouchers (0 = current).
  int oldestOverdueDays(DateTime today) => vouchers.fold<int>(
      0, (max, v) => daysOverdue(v, today) > max ? daysOverdue(v, today) : max);

  @override
  List<Object?> get props =>
      [studentId, studentName, rollNumber, vouchers, byBucket];
}

class DuesAgeing extends Equatable {
  final Map<AgeingBucket, double> totalsByBucket;
  final List<StudentDues> students; // highest dues first

  const DuesAgeing({required this.totalsByBucket, required this.students});

  double get grandTotal =>
      totalsByBucket.values.fold<double>(0, (sum, v) => sum + v);

  @override
  List<Object?> get props => [totalsByBucket, students];
}

/// Buckets every voucher with a balance by days overdue and groups
/// per student (by student id, falling back to roll+name for legacy
/// vouchers without a student link).
DuesAgeing buildDuesAgeing(List<FeeVoucher> vouchers, DateTime today) {
  final totals = {for (final bucket in AgeingBucket.values) bucket: 0.0};
  final grouped = <String, List<FeeVoucher>>{};
  for (final voucher in vouchers) {
    if (voucher.remainingAmount <= 0) continue;
    final bucket = ageingBucketFor(daysOverdue(voucher, today));
    totals[bucket] = totals[bucket]! + voucher.remainingAmount;
    final key = voucher.studentId.trim().isNotEmpty
        ? 'id:${voucher.studentId.trim()}'
        : 'roll:${voucher.rollNumber.trim().toLowerCase()}'
            '|${voucher.studentName.trim().toLowerCase()}';
    grouped.putIfAbsent(key, () => []).add(voucher);
  }

  final students = <StudentDues>[];
  for (final entry in grouped.entries) {
    final list = entry.value..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final byBucket = {for (final bucket in AgeingBucket.values) bucket: 0.0};
    for (final voucher in list) {
      final bucket = ageingBucketFor(daysOverdue(voucher, today));
      byBucket[bucket] = byBucket[bucket]! + voucher.remainingAmount;
    }
    students.add(StudentDues(
      studentId: list.first.studentId,
      studentName: list.first.studentName,
      rollNumber: list.first.rollNumber,
      vouchers: List.unmodifiable(list),
      byBucket: byBucket,
    ));
  }
  students.sort((a, b) => b.totalDue.compareTo(a.totalDue));

  return DuesAgeing(totalsByBucket: totals, students: students);
}

// ---------------------------------------------------------------------------
// Voucher status / payment reversal
// ---------------------------------------------------------------------------

/// Status for a voucher with [payableAmount] and [paidAmount].
/// (Overdue is a display concern derived from the due date; stored
/// status stays paid/partial/pending like the existing app.)
FeeStatus voucherStatusFor({
  required double payableAmount,
  required double paidAmount,
}) {
  if (paidAmount >= payableAmount) return FeeStatus.paid;
  if (paidAmount > 0) return FeeStatus.partial;
  return FeeStatus.pending;
}

/// Recomputes a voucher after reversing a payment of [reversedAmount].
///
/// Paid is reduced by the reversed amount rather than re-summed from
/// fee_payments, because collections made before Phase 6b have no
/// payment rows and must not vanish from the paid total.
({double paidAmount, FeeStatus status}) recomputeAfterReversal({
  required FeeVoucher voucher,
  required double reversedAmount,
}) {
  var paid = voucher.paidAmount - reversedAmount;
  if (paid < 0) paid = 0;
  return (
    paidAmount: roundMoney(paid),
    status: voucherStatusFor(
        payableAmount: voucher.payableAmount, paidAmount: paid),
  );
}

/// Validates a manual discount against a voucher: discount may not
/// exceed gross + fine - already paid (payable must stay >= paid).
/// Returns the maximum allowed discount.
double maxManualDiscount(FeeVoucher voucher) {
  final max = voucher.totalAmount + voucher.lateFineAmount - voucher.paidAmount;
  return max > 0 ? roundMoney(max) : 0;
}

// ---------------------------------------------------------------------------
// Donation fund balances
// ---------------------------------------------------------------------------

/// Balance (total received) and count per fund id, from donation
/// rows. Funds with no donations are absent (balance 0).
Map<String, ({double balance, int count})> fundBalances(
  Iterable<Donation> donations,
) {
  final result = <String, ({double balance, int count})>{};
  for (final donation in donations) {
    final current = result[donation.fundId];
    result[donation.fundId] = (
      balance: (current?.balance ?? 0) + donation.amount,
      count: (current?.count ?? 0) + 1,
    );
  }
  return result;
}
