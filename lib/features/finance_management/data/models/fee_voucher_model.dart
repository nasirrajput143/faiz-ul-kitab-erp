import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';

class FeeVoucherModel extends FeeVoucher {
  const FeeVoucherModel({
    required super.id,
    required super.studentId,
    required super.studentName,
    required super.rollNumber,
    required super.month,
    required super.totalAmount,
    required super.paidAmount,
    required super.status,
    required super.dueDate,
    super.paymentDate,
  });

  factory FeeVoucherModel.fromJson(Map<String, dynamic> json) {
    return FeeVoucherModel(
      id: json['id'] as String? ?? '',
      studentId: json['student_id'] as String? ?? '',
      studentName: json['student_name'] as String? ?? '',
      rollNumber: json['roll_number'] as String? ?? '',
      month: json['month'] as String? ?? '',
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      paidAmount: (json['paid_amount'] as num?)?.toDouble() ?? 0.0,
      status: FeeStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => FeeStatus.pending,
      ),
      dueDate: json['due_date'] != null
          ? DateTime.parse(json['due_date'] as String)
          : DateTime.now(),
      paymentDate: json['payment_date'] != null
          ? DateTime.parse(json['payment_date'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_id': studentId,
      'student_name': studentName,
      'roll_number': rollNumber,
      'month': month,
      'total_amount': totalAmount,
      'paid_amount': paidAmount,
      'status': status.name,
      'due_date': dueDate.toIso8601String(),
      'payment_date': paymentDate?.toIso8601String(),
    };
  }

  /// Payload for the Supabase `fee_vouchers` table.
  ///
  /// `id` and `student_id` are uuid columns, so UI-generated placeholder
  /// values are omitted and Postgres generates/keeps the real uuid. Dates
  /// are `date` columns, so they are sent as `yyyy-MM-dd` only.
  Map<String, dynamic> toSupabaseJson() {
    final map = <String, dynamic>{
      'student_name': studentName,
      'roll_number': rollNumber,
      'month': month,
      'total_amount': totalAmount,
      'paid_amount': paidAmount,
      'status': status.name,
      'due_date': _dateOnly(dueDate),
      'payment_date': paymentDate == null ? null : _dateOnly(paymentDate!),
    };
    if (isUuidValue(id)) {
      map['id'] = id;
    }
    if (isUuidValue(studentId)) {
      map['student_id'] = studentId;
    }
    return map;
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
