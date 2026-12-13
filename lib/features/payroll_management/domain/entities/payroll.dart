import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';

/// Phase 6b payroll entities (supabase/phase6b_finance.sql).
/// Access: admin/principal manage, accountant read-only (RLS + UI).

/// Standing salary for one teacher: basic + allowance/deduction rows.
/// [basic] is prefilled from teachers.salary_basic (Phase 6a) when a
/// profile is first created.
class SalaryProfile extends Equatable {
  final String id;
  final String teacherId;
  final String teacherName;
  final String employeeId;
  final double basic;
  final List<AmountRow> allowances;
  final List<AmountRow> deductions;
  final bool isActive;

  const SalaryProfile({
    required this.id,
    required this.teacherId,
    this.teacherName = '',
    this.employeeId = '',
    required this.basic,
    this.allowances = const [],
    this.deductions = const [],
    this.isActive = true,
  });

  double get allowancesTotal =>
      allowances.fold<double>(0, (sum, row) => sum + row.amount);
  double get deductionsTotal =>
      deductions.fold<double>(0, (sum, row) => sum + row.amount);

  factory SalaryProfile.fromJson(Map<String, dynamic> json,
          {String teacherName = '', String employeeId = ''}) =>
      SalaryProfile(
        id: json['id']?.toString() ?? '',
        teacherId: json['teacher_id']?.toString() ?? '',
        teacherName: teacherName,
        employeeId: employeeId,
        basic: (json['basic'] as num?)?.toDouble() ?? 0,
        allowances: AmountRow.listFromJson(json['allowances']),
        deductions: AmountRow.listFromJson(json['deductions']),
        isActive: json['is_active'] as bool? ?? true,
      );

  @override
  List<Object?> get props => [
        id,
        teacherId,
        teacherName,
        employeeId,
        basic,
        allowances,
        deductions,
        isActive,
      ];
}

enum PayrollRunStatus { draft, finalized, paid }

extension PayrollRunStatusLabel on PayrollRunStatus {
  String get label => switch (this) {
        PayrollRunStatus.draft => 'Draft / مسودہ',
        PayrollRunStatus.finalized => 'Finalized / حتمی',
        PayrollRunStatus.paid => 'Paid / ادا شدہ',
      };

  static PayrollRunStatus fromName(String? name) => PayrollRunStatus.values
      .firstWhere((s) => s.name == name, orElse: () => PayrollRunStatus.draft);
}

/// One month's payroll. Draft runs can be regenerated/adjusted;
/// finalizing locks the run and applies advance recovery; payslips
/// are then marked paid (individually or all at once).
class PayrollRun extends Equatable {
  final String id;
  final String month;
  final PayrollRunStatus status;
  final double totalAmount;
  final DateTime? createdAt;
  final DateTime? finalizedAt;

  const PayrollRun({
    required this.id,
    required this.month,
    this.status = PayrollRunStatus.draft,
    this.totalAmount = 0,
    this.createdAt,
    this.finalizedAt,
  });

  bool get isDraft => status == PayrollRunStatus.draft;

  factory PayrollRun.fromJson(Map<String, dynamic> json) => PayrollRun(
        id: json['id']?.toString() ?? '',
        month: json['month']?.toString() ?? '',
        status: PayrollRunStatusLabel.fromName(json['status']?.toString()),
        totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
        finalizedAt: DateTime.tryParse(json['finalized_at']?.toString() ?? ''),
      );

  @override
  List<Object?> get props =>
      [id, month, status, totalAmount, createdAt, finalizedAt];
}

/// One teacher's pay for one run.
/// net = basic + allowances + bonus
///       - deductions - absentDeduction - advanceRecovery
/// (never below 0; see payroll_math).
class Payslip extends Equatable {
  final String id;
  final String runId;
  final String teacherId;
  final String teacherName;
  final String employeeId;
  final String designation;
  final double basic;
  final List<AmountRow> allowances;
  final List<AmountRow> deductions;
  final double allowancesTotal;
  final double deductionsTotal;
  final double advanceRecovery;
  final int absentDays;
  final double absentDeduction;
  final double bonus;
  final double netAmount;
  final bool isPaid;
  final DateTime? paidAt;

  const Payslip({
    required this.id,
    required this.runId,
    required this.teacherId,
    this.teacherName = '',
    this.employeeId = '',
    this.designation = '',
    required this.basic,
    this.allowances = const [],
    this.deductions = const [],
    this.allowancesTotal = 0,
    this.deductionsTotal = 0,
    this.advanceRecovery = 0,
    this.absentDays = 0,
    this.absentDeduction = 0,
    this.bonus = 0,
    required this.netAmount,
    this.isPaid = false,
    this.paidAt,
  });

  Payslip copyWith({
    double? advanceRecovery,
    int? absentDays,
    double? absentDeduction,
    double? bonus,
    double? netAmount,
    bool? isPaid,
    DateTime? paidAt,
  }) {
    return Payslip(
      id: id,
      runId: runId,
      teacherId: teacherId,
      teacherName: teacherName,
      employeeId: employeeId,
      designation: designation,
      basic: basic,
      allowances: allowances,
      deductions: deductions,
      allowancesTotal: allowancesTotal,
      deductionsTotal: deductionsTotal,
      advanceRecovery: advanceRecovery ?? this.advanceRecovery,
      absentDays: absentDays ?? this.absentDays,
      absentDeduction: absentDeduction ?? this.absentDeduction,
      bonus: bonus ?? this.bonus,
      netAmount: netAmount ?? this.netAmount,
      isPaid: isPaid ?? this.isPaid,
      paidAt: paidAt ?? this.paidAt,
    );
  }

  factory Payslip.fromJson(Map<String, dynamic> json,
          {String teacherName = '',
          String employeeId = '',
          String designation = ''}) =>
      Payslip(
        id: json['id']?.toString() ?? '',
        runId: json['run_id']?.toString() ?? '',
        teacherId: json['teacher_id']?.toString() ?? '',
        teacherName: teacherName,
        employeeId: employeeId,
        designation: designation,
        basic: (json['basic'] as num?)?.toDouble() ?? 0,
        allowances: AmountRow.listFromJson(json['allowances']),
        deductions: AmountRow.listFromJson(json['deductions']),
        allowancesTotal: (json['allowances_total'] as num?)?.toDouble() ?? 0,
        deductionsTotal: (json['deductions_total'] as num?)?.toDouble() ?? 0,
        advanceRecovery: (json['advance_recovery'] as num?)?.toDouble() ?? 0,
        absentDays: (json['absent_days'] as num?)?.toInt() ?? 0,
        absentDeduction: (json['absent_deduction'] as num?)?.toDouble() ?? 0,
        bonus: (json['bonus'] as num?)?.toDouble() ?? 0,
        netAmount: (json['net_amount'] as num?)?.toDouble() ?? 0,
        isPaid: json['status']?.toString() == 'paid',
        paidAt: DateTime.tryParse(json['paid_at']?.toString() ?? ''),
      );

  @override
  List<Object?> get props => [
        id,
        runId,
        teacherId,
        teacherName,
        employeeId,
        designation,
        basic,
        allowances,
        deductions,
        allowancesTotal,
        deductionsTotal,
        advanceRecovery,
        absentDays,
        absentDeduction,
        bonus,
        netAmount,
        isPaid,
        paidAt,
      ];
}

enum AdvanceStatus { outstanding, partial, recovered }

extension AdvanceStatusLabel on AdvanceStatus {
  String get label => switch (this) {
        AdvanceStatus.outstanding => 'Outstanding / بقایا',
        AdvanceStatus.partial => 'Partly recovered / جزوی وصول',
        AdvanceStatus.recovered => 'Recovered / مکمل وصول',
      };
}

/// Salary advance (پیشگی) given to a teacher, recovered oldest-first
/// from payslips when a payroll run is finalized.
class SalaryAdvance extends Equatable {
  final String id;
  final String teacherId;
  final String teacherName;
  final double amount;
  final double recoveredAmount;
  final DateTime date;
  final String reason;
  final DateTime? createdAt;

  const SalaryAdvance({
    required this.id,
    required this.teacherId,
    this.teacherName = '',
    required this.amount,
    this.recoveredAmount = 0,
    required this.date,
    this.reason = '',
    this.createdAt,
  });

  double get outstanding {
    final remaining = amount - recoveredAmount;
    return remaining > 0 ? remaining : 0;
  }

  AdvanceStatus get status {
    if (recoveredAmount >= amount) return AdvanceStatus.recovered;
    if (recoveredAmount > 0) return AdvanceStatus.partial;
    return AdvanceStatus.outstanding;
  }

  factory SalaryAdvance.fromJson(Map<String, dynamic> json,
          {String teacherName = ''}) =>
      SalaryAdvance(
        id: json['id']?.toString() ?? '',
        teacherId: json['teacher_id']?.toString() ?? '',
        teacherName: teacherName,
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        recoveredAmount: (json['recovered_amount'] as num?)?.toDouble() ?? 0,
        date:
            DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
        reason: json['reason']?.toString() ?? '',
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      );

  @override
  List<Object?> get props => [
        id,
        teacherId,
        teacherName,
        amount,
        recoveredAmount,
        date,
        reason,
        createdAt,
      ];
}
