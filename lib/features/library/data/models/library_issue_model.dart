/// One loan in `public.library_issues` (Phase 8 SQL:
/// supabase/phase8_daily.sql).
///
/// [memberType] is 'student' or 'teacher'; [memberId] is that
/// student's/teachers's record id (plain uuid, no FK — same
/// convention as leave_applications' person link, so deleting a
/// person record never destroys loan history). [memberName] is a
/// snapshot taken at issue time so history stays readable.
/// [returnedAt] null = the book is still out. [fineAmount] is set
/// at return time from the configured per-day fine (default OFF).
class LibraryIssueModel {
  final String id;
  final String bookId;
  final String memberType; // 'student' | 'teacher'
  final String memberId;
  final String memberName;
  final DateTime issuedAt;
  final DateTime dueDate;
  final DateTime? returnedAt;
  final double fineAmount;
  final bool finePaid;
  final String? createdBy;
  final DateTime? createdAt;

  const LibraryIssueModel({
    this.id = '',
    required this.bookId,
    required this.memberType,
    required this.memberId,
    required this.memberName,
    required this.issuedAt,
    required this.dueDate,
    this.returnedAt,
    this.fineAmount = 0,
    this.finePaid = false,
    this.createdBy,
    this.createdAt,
  });

  bool get isActive => returnedAt == null;
  bool get isReturned => returnedAt != null;
  bool get hasUnpaidFine => fineAmount > 0 && !finePaid;

  factory LibraryIssueModel.fromJson(Map<String, dynamic> json) {
    return LibraryIssueModel(
      id: json['id']?.toString() ?? '',
      bookId: json['book_id']?.toString() ?? '',
      memberType:
          (json['member_type']?.toString() ?? 'student').toLowerCase().trim(),
      memberId: json['member_id']?.toString() ?? '',
      memberName: json['member_name']?.toString() ?? '',
      issuedAt: DateTime.tryParse(json['issued_at']?.toString() ?? '') ??
          DateTime.now(),
      dueDate: DateTime.tryParse(json['due_date']?.toString() ?? '') ??
          DateTime.now(),
      returnedAt: DateTime.tryParse(json['returned_at']?.toString() ?? ''),
      fineAmount: (json['fine_amount'] as num?)?.toDouble() ?? 0,
      finePaid: json['fine_paid'] as bool? ?? false,
      createdBy: json['created_by']?.toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toSupabaseJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'book_id': bookId,
      'member_type': memberType.toLowerCase().trim(),
      'member_id': memberId,
      'member_name': memberName.trim(),
      'issued_at': issuedAt.toUtc().toIso8601String(),
      'due_date': _dateOnly(dueDate),
      'returned_at': returnedAt?.toUtc().toIso8601String(),
      'fine_amount': fineAmount,
      'fine_paid': finePaid,
      if (createdBy != null && createdBy!.isNotEmpty) 'created_by': createdBy,
    };
  }

  static String _dateOnly(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  LibraryIssueModel copyWith({
    String? id,
    String? bookId,
    String? memberType,
    String? memberId,
    String? memberName,
    DateTime? issuedAt,
    DateTime? dueDate,
    DateTime? returnedAt,
    double? fineAmount,
    bool? finePaid,
    String? createdBy,
    DateTime? createdAt,
  }) {
    return LibraryIssueModel(
      id: id ?? this.id,
      bookId: bookId ?? this.bookId,
      memberType: memberType ?? this.memberType,
      memberId: memberId ?? this.memberId,
      memberName: memberName ?? this.memberName,
      issuedAt: issuedAt ?? this.issuedAt,
      dueDate: dueDate ?? this.dueDate,
      returnedAt: returnedAt ?? this.returnedAt,
      fineAmount: fineAmount ?? this.fineAmount,
      finePaid: finePaid ?? this.finePaid,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
