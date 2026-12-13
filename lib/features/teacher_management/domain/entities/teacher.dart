import 'package:equatable/equatable.dart';

class Teacher extends Equatable {
  final String id;
  final String name;
  final String employeeId;
  final String designation;
  final String department;
  final String phone;
  final String qualification;
  final DateTime joiningDate;
  final String status; // Active, On Leave, Resigned

  // Phase 6a: richer profile (all optional; null until
  // supabase/phase6a_structure.sql has run and values are set).
  // salaryBasic/bank details feed the later payroll workstream;
  // the profile UI only shows them to admin/principal.
  final String? cnic;
  final double? salaryBasic;
  final String? bankName;
  final String? bankAccount;
  final String? address;

  /// Path inside the private Supabase Storage 'photos' bucket
  /// (e.g. teachers/<id>.jpg), shown via a signed URL.
  final String? photoPath;

  const Teacher({
    required this.id,
    required this.name,
    required this.employeeId,
    required this.designation,
    required this.department,
    required this.phone,
    required this.qualification,
    required this.joiningDate,
    required this.status,
    this.cnic,
    this.salaryBasic,
    this.bankName,
    this.bankAccount,
    this.address,
    this.photoPath,
  });

  /// True when any Phase 6a profile value is set — used to decide
  /// whether a pre-SQL save actually dropped information.
  bool get hasPhase6Details =>
      (cnic?.trim().isNotEmpty ?? false) ||
      salaryBasic != null ||
      (bankName?.trim().isNotEmpty ?? false) ||
      (bankAccount?.trim().isNotEmpty ?? false) ||
      (address?.trim().isNotEmpty ?? false) ||
      (photoPath?.trim().isNotEmpty ?? false);

  Teacher copyWith({
    String? id,
    String? name,
    String? employeeId,
    String? designation,
    String? department,
    String? phone,
    String? qualification,
    DateTime? joiningDate,
    String? status,
    String? cnic,
    double? salaryBasic,
    String? bankName,
    String? bankAccount,
    String? address,
    String? photoPath,
  }) {
    return Teacher(
      id: id ?? this.id,
      name: name ?? this.name,
      employeeId: employeeId ?? this.employeeId,
      designation: designation ?? this.designation,
      department: department ?? this.department,
      phone: phone ?? this.phone,
      qualification: qualification ?? this.qualification,
      joiningDate: joiningDate ?? this.joiningDate,
      status: status ?? this.status,
      cnic: cnic ?? this.cnic,
      salaryBasic: salaryBasic ?? this.salaryBasic,
      bankName: bankName ?? this.bankName,
      bankAccount: bankAccount ?? this.bankAccount,
      address: address ?? this.address,
      photoPath: photoPath ?? this.photoPath,
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        employeeId,
        designation,
        department,
        phone,
        qualification,
        joiningDate,
        status,
        cnic,
        salaryBasic,
        bankName,
        bankAccount,
        address,
        photoPath,
      ];
}
