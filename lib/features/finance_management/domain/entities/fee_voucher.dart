import 'package:equatable/equatable.dart';

enum FeeStatus { paid, partial, pending, overdue }

/// One fee voucher.
///
/// Phase 6b money meaning (supabase/phase6b_finance.sql):
///   payable   = totalAmount - discountAmount + lateFineAmount
///   remaining = payable - paidAmount   (never below 0 for display)
/// [totalAmount] stays the gross fee, so old vouchers (discount/fine
/// default 0) behave exactly as before.
class FeeVoucher extends Equatable {
  final String id;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final String month;
  final double totalAmount;
  final double paidAmount;
  final FeeStatus status;
  final DateTime dueDate;
  final DateTime? paymentDate;

  // Phase 6b (all optional; 0/null until the SQL has run / values set).
  final double discountAmount;
  final String? discountReason;
  final double lateFineAmount;
  final String? lateFineReason;
  final String? classId;

  const FeeVoucher({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    required this.month,
    required this.totalAmount,
    required this.paidAmount,
    required this.status,
    required this.dueDate,
    this.paymentDate,
    this.discountAmount = 0,
    this.discountReason,
    this.lateFineAmount = 0,
    this.lateFineReason,
    this.classId,
  });

  /// What the student actually has to pay: gross - discount + fine.
  double get payableAmount => totalAmount - discountAmount + lateFineAmount;

  /// Balance still due, clamped at 0 (a discount granted after a
  /// payment can make payable < paid; that is "fully paid", not a
  /// negative due).
  double get remainingAmount {
    final remaining = payableAmount - paidAmount;
    return remaining > 0 ? remaining : 0;
  }

  bool get hasDiscount => discountAmount > 0;
  bool get hasLateFine => lateFineAmount > 0;

  FeeVoucher copyWith({
    String? id,
    String? studentId,
    String? studentName,
    String? rollNumber,
    String? month,
    double? totalAmount,
    double? paidAmount,
    FeeStatus? status,
    DateTime? dueDate,
    DateTime? paymentDate,
    double? discountAmount,
    String? discountReason,
    double? lateFineAmount,
    String? lateFineReason,
    String? classId,
  }) {
    return FeeVoucher(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      rollNumber: rollNumber ?? this.rollNumber,
      month: month ?? this.month,
      totalAmount: totalAmount ?? this.totalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      status: status ?? this.status,
      dueDate: dueDate ?? this.dueDate,
      paymentDate: paymentDate ?? this.paymentDate,
      discountAmount: discountAmount ?? this.discountAmount,
      discountReason: discountReason ?? this.discountReason,
      lateFineAmount: lateFineAmount ?? this.lateFineAmount,
      lateFineReason: lateFineReason ?? this.lateFineReason,
      classId: classId ?? this.classId,
    );
  }

  @override
  List<Object?> get props => [
        id,
        studentId,
        studentName,
        rollNumber,
        month,
        totalAmount,
        paidAmount,
        status,
        dueDate,
        paymentDate,
        discountAmount,
        discountReason,
        lateFineAmount,
        lateFineReason,
        classId,
      ];
}
