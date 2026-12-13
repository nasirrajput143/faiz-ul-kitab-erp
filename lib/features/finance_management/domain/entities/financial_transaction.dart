import 'package:equatable/equatable.dart';

enum TransactionType { income, expense }

class FinancialTransaction extends Equatable {
  final String id;
  final String title;
  final String category;
  final double amount;
  final TransactionType type;
  final DateTime date;
  final String referenceNumber;

  const FinancialTransaction({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.type,
    required this.date,
    required this.referenceNumber,
  });

  @override
  List<Object?> get props => [
        id,
        title,
        category,
        amount,
        type,
        date,
        referenceNumber,
      ];
}
