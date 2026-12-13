import 'package:equatable/equatable.dart';

/// Phase 6b finance-depth entities: fee structures, concessions,
/// payment history, late-fine settings and donation funds.
/// (Payroll entities live in payroll_management.)
/// Tables are created by supabase/phase6b_finance.sql; before it runs
/// the datasources throw Phase6bSetupException and screens show the
/// Urdu setup state instead of these objects.

/// How a fee payment / donation was received.
enum PaymentMethod { cash, bank, online }

extension PaymentMethodLabel on PaymentMethod {
  String get label => switch (this) {
        PaymentMethod.cash => 'Cash / نقد',
        PaymentMethod.bank => 'Bank / بینک',
        PaymentMethod.online => 'Online / آن لائن',
      };

  static PaymentMethod fromName(String? name) => PaymentMethod.values
      .firstWhere((m) => m.name == name, orElse: () => PaymentMethod.cash);
}

/// One named amount row, used for fee heads (tuition/admission/exam/
/// other) and salary allowance/deduction rows. Stored as jsonb
/// [{"name": ..., "amount": ...}].
class AmountRow extends Equatable {
  final String name;
  final double amount;

  const AmountRow({required this.name, required this.amount});

  Map<String, dynamic> toJson() => {'name': name, 'amount': amount};

  factory AmountRow.fromJson(Map<String, dynamic> json) => AmountRow(
        name: json['name']?.toString() ?? '',
        amount: json['amount'] is num
            ? (json['amount'] as num).toDouble()
            : double.tryParse(json['amount']?.toString() ?? '') ?? 0,
      );

  /// Tolerant jsonb list parsing: null / non-list / bad rows -> [].
  static List<AmountRow> listFromJson(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map) AmountRow.fromJson(Map<String, dynamic>.from(item)),
    ].where((row) => row.name.trim().isNotEmpty || row.amount != 0).toList();
  }

  static List<Map<String, dynamic>> listToJson(List<AmountRow> rows) =>
      [for (final row in rows) row.toJson()];

  @override
  List<Object?> get props => [name, amount];
}

/// Monthly fee for one class. [classId] is null when Phase 6a
/// structure is not set up / the grade has no class row; then
/// [className] (grade text) is the matching key.
class FeeStructure extends Equatable {
  final String id;
  final String? classId;
  final String className;
  final double monthlyAmount;
  final List<AmountRow> heads;
  final String academicYear;
  final bool isActive;

  const FeeStructure({
    required this.id,
    this.classId,
    required this.className,
    required this.monthlyAmount,
    this.heads = const [],
    this.academicYear = '',
    this.isActive = true,
  });

  factory FeeStructure.fromJson(Map<String, dynamic> json) => FeeStructure(
        id: json['id']?.toString() ?? '',
        classId: json['class_id']?.toString(),
        className: json['class_name']?.toString() ?? '',
        monthlyAmount: (json['monthly_amount'] as num?)?.toDouble() ?? 0,
        heads: AmountRow.listFromJson(json['heads']),
        academicYear: json['academic_year']?.toString() ?? '',
        isActive: json['is_active'] as bool? ?? true,
      );

  @override
  List<Object?> get props =>
      [id, classId, className, monthlyAmount, heads, academicYear, isActive];
}

enum ConcessionType { sibling, scholarship, staff, other }

extension ConcessionTypeLabel on ConcessionType {
  String get label => switch (this) {
        ConcessionType.sibling => 'Sibling / بہن بھائی',
        ConcessionType.scholarship => 'Scholarship / وظیفہ',
        ConcessionType.staff => 'Staff / عملہ',
        ConcessionType.other => 'Other / دیگر',
      };

  static ConcessionType fromName(String? name) => ConcessionType.values
      .firstWhere((t) => t.name == name, orElse: () => ConcessionType.other);
}

enum ConcessionMode { percent, fixed }

/// A standing discount for one student, applied at bulk generation.
/// Several active concessions stack (each percent is of the gross
/// fee, not compounding), capped at the gross fee — see finance_math.
class StudentConcession extends Equatable {
  final String id;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final ConcessionType type;
  final ConcessionMode mode;
  final double value;
  final String reason;
  final bool isActive;

  const StudentConcession({
    required this.id,
    required this.studentId,
    this.studentName = '',
    this.rollNumber = '',
    required this.type,
    required this.mode,
    required this.value,
    this.reason = '',
    this.isActive = true,
  });

  String get valueLabel => mode == ConcessionMode.percent
      ? '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)}%'
      : 'PKR ${value.toStringAsFixed(0)}';

  factory StudentConcession.fromJson(Map<String, dynamic> json,
          {String studentName = '', String rollNumber = ''}) =>
      StudentConcession(
        id: json['id']?.toString() ?? '',
        studentId: json['student_id']?.toString() ?? '',
        studentName: studentName,
        rollNumber: rollNumber,
        type: ConcessionTypeLabel.fromName(json['type']?.toString()),
        mode: json['mode']?.toString() == 'fixed'
            ? ConcessionMode.fixed
            : ConcessionMode.percent,
        value: (json['value'] as num?)?.toDouble() ?? 0,
        reason: json['reason']?.toString() ?? '',
        isActive: json['is_active'] as bool? ?? true,
      );

  @override
  List<Object?> get props => [
        id,
        studentId,
        studentName,
        rollNumber,
        type,
        mode,
        value,
        reason,
        isActive,
      ];
}

/// One recorded collection against a voucher (fee_payments row).
/// Reversed payments stay visible with their reason; they no longer
/// count towards the voucher's paid amount.
class FeePayment extends Equatable {
  final String id;
  final String voucherId;
  final double amount;
  final PaymentMethod method;
  final DateTime? paidAt;
  final bool isReversed;
  final String? reversalReason;
  final DateTime? reversedAt;

  // Denormalised from the voucher for history lists.
  final String studentName;
  final String rollNumber;
  final String month;

  const FeePayment({
    required this.id,
    required this.voucherId,
    required this.amount,
    this.method = PaymentMethod.cash,
    this.paidAt,
    this.isReversed = false,
    this.reversalReason,
    this.reversedAt,
    this.studentName = '',
    this.rollNumber = '',
    this.month = '',
  });

  factory FeePayment.fromJson(Map<String, dynamic> json,
          {String studentName = '',
          String rollNumber = '',
          String month = ''}) =>
      FeePayment(
        id: json['id']?.toString() ?? '',
        voucherId: json['voucher_id']?.toString() ?? '',
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        method: PaymentMethodLabel.fromName(json['method']?.toString()),
        paidAt: DateTime.tryParse(json['paid_at']?.toString() ?? ''),
        isReversed: json['status']?.toString() == 'reversed',
        reversalReason: json['reversal_reason']?.toString(),
        reversedAt: DateTime.tryParse(json['reversed_at']?.toString() ?? ''),
        studentName: studentName,
        rollNumber: rollNumber,
        month: month,
      );

  @override
  List<Object?> get props => [
        id,
        voucherId,
        amount,
        method,
        paidAt,
        isReversed,
        reversalReason,
        reversedAt,
        studentName,
        rollNumber,
        month,
      ];
}

/// Late-fine configuration from institution_settings (Phase 6b).
/// Disabled by default; a fine is only ever *suggested* by the dues
/// screen and applied per voucher by finance staff.
class LateFineSettings extends Equatable {
  final bool enabled;
  final double amount;
  final int graceDays;

  const LateFineSettings({
    this.enabled = false,
    this.amount = 0,
    this.graceDays = 0,
  });

  @override
  List<Object?> get props => [enabled, amount, graceDays];
}

enum FundType { zakat, sadaqah, general, building, other }

extension FundTypeLabel on FundType {
  String get label => switch (this) {
        FundType.zakat => 'Zakat / زکوٰۃ',
        FundType.sadaqah => 'Sadaqah / صدقہ',
        FundType.general => 'General / عمومی',
        FundType.building => 'Building / تعمیرات',
        FundType.other => 'Other / دیگر',
      };

  static FundType fromName(String? name) => FundType.values
      .firstWhere((t) => t.name == name, orElse: () => FundType.general);
}

/// A donation fund (zakat, sadaqah, ...). [balance] is the total
/// received into the fund; donations are NOT financial_transactions
/// and never count into fee income / net balance (see README).
class DonationFund extends Equatable {
  final String id;
  final String name;
  final FundType type;
  final bool isActive;
  final double balance;
  final int donationCount;

  const DonationFund({
    required this.id,
    required this.name,
    required this.type,
    this.isActive = true,
    this.balance = 0,
    this.donationCount = 0,
  });

  factory DonationFund.fromJson(Map<String, dynamic> json,
          {double balance = 0, int donationCount = 0}) =>
      DonationFund(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        type: FundTypeLabel.fromName(json['type']?.toString()),
        isActive: json['is_active'] as bool? ?? true,
        balance: balance,
        donationCount: donationCount,
      );

  @override
  List<Object?> get props => [id, name, type, isActive, balance, donationCount];
}

class Donation extends Equatable {
  final String id;
  final String fundId;
  final String fundName;
  final String? donorName; // null/empty = anonymous
  final double amount;
  final DateTime date;
  final PaymentMethod method;
  final String note;

  const Donation({
    required this.id,
    required this.fundId,
    this.fundName = '',
    this.donorName,
    required this.amount,
    required this.date,
    this.method = PaymentMethod.cash,
    this.note = '',
  });

  bool get isAnonymous => donorName == null || donorName!.trim().isEmpty;

  String get donorLabel =>
      isAnonymous ? 'Anonymous / گمنام' : donorName!.trim();

  factory Donation.fromJson(Map<String, dynamic> json,
          {String fundName = ''}) =>
      Donation(
        id: json['id']?.toString() ?? '',
        fundId: json['fund_id']?.toString() ?? '',
        fundName: fundName,
        donorName: json['donor_name']?.toString(),
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        date:
            DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
        method: PaymentMethodLabel.fromName(json['method']?.toString()),
        note: json['note']?.toString() ?? '',
      );

  @override
  List<Object?> get props =>
      [id, fundId, fundName, donorName, amount, date, method, note];
}

/// Outcome of collecting a fee. [historyRecorded] is false when the
/// fee_payments table does not exist yet (phase6b SQL not run): the
/// voucher was still updated the old way and the UI shows the Urdu
/// setup notice alongside the success message.
class FeePaymentResult extends Equatable {
  final bool historyRecorded;
  final String voucherId;

  const FeePaymentResult({required this.historyRecorded, this.voucherId = ''});

  @override
  List<Object?> get props => [historyRecorded, voucherId];
}
