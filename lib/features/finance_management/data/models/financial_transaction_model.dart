import 'package:faiz_ul_kitab/features/finance_management/domain/entities/financial_transaction.dart';

class FinancialTransactionModel extends FinancialTransaction {
  const FinancialTransactionModel({
    required super.id,
    required super.title,
    required super.category,
    required super.amount,
    required super.type,
    required super.date,
    required super.referenceNumber,
  });

  factory FinancialTransactionModel.fromJson(Map<String, dynamic> json) {
    return FinancialTransactionModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      category: json['category'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      type: json['type'] == 'expense' ? TransactionType.expense : TransactionType.income,
      date: json['date'] != null ? DateTime.parse(json['date'] as String) : DateTime.now(),
      referenceNumber: json['reference_number'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'category': category,
      'amount': amount,
      'type': type.name,
      'date': date.toIso8601String(),
      'reference_number': referenceNumber,
    };
  }
}
