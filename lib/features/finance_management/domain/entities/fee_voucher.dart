import 'package:equatable/equatable.dart';

enum FeeStatus { paid, partial, pending, overdue }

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
  });

  double get remainingAmount => totalAmount - paidAmount;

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
      ];
}
