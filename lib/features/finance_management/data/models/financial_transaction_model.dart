import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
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
      type: json['type'] == 'expense'
          ? TransactionType.expense
          : TransactionType.income,
      date: json['date'] != null
          ? DateTime.parse(json['date'] as String)
          : DateTime.now(),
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

  /// Payload for the Supabase `financial_transactions` table.
  ///
  /// `id` is a uuid column, so UI-generated placeholder values are omitted
  /// and Postgres generates the real uuid. `date` is a `date` column, so it
  /// is sent as `yyyy-MM-dd` only.
  Map<String, dynamic> toSupabaseJson() {
    final map = <String, dynamic>{
      'title': title,
      'category': category,
      'amount': amount,
      'type': type.name,
      'date': _dateOnly(date),
      'reference_number': referenceNumber,
    };
    if (isUuidValue(id)) {
      map['id'] = id;
    }
    return map;
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
