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
    super.discountAmount,
    super.discountReason,
    super.lateFineAmount,
    super.lateFineReason,
    super.classId,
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
      // Phase 6b columns; absent (pre-SQL rows) parse as 0/null.
      discountAmount: (json['discount_amount'] as num?)?.toDouble() ?? 0.0,
      discountReason: json['discount_reason'] as String?,
      lateFineAmount: (json['late_fine_amount'] as num?)?.toDouble() ?? 0.0,
      lateFineReason: json['late_fine_reason'] as String?,
      classId: json['class_id'] as String?,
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
      'discount_amount': discountAmount,
      'discount_reason': discountReason,
      'late_fine_amount': lateFineAmount,
      'late_fine_reason': lateFineReason,
      'class_id': classId,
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
    // Phase 6b columns are only sent when they carry a value, so
    // creating a plain voucher keeps working before
    // supabase/phase6b_finance.sql has run (the columns do not exist
    // yet and PostgREST would reject the whole insert).
    if (discountAmount != 0) map['discount_amount'] = discountAmount;
    if (discountReason != null && discountReason!.trim().isNotEmpty) {
      map['discount_reason'] = discountReason!.trim();
    }
    if (lateFineAmount != 0) map['late_fine_amount'] = lateFineAmount;
    if (lateFineReason != null && lateFineReason!.trim().isNotEmpty) {
      map['late_fine_reason'] = lateFineReason!.trim();
    }
    if (classId != null && isUuidValue(classId!)) {
      map['class_id'] = classId;
    }
    return map;
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
