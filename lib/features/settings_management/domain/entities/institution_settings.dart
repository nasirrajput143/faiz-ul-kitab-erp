import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';

class InstitutionSettings extends Equatable {
  final String institutionName;
  final String address;
  final String contactPhone;
  final String email;
  final String academicYear;
  final bool isDarkMode;
  final String language;
  final bool autoBackupEnabled;

  // Phase 6b late-fine settings (institution_settings columns added by
  // supabase/phase6b_finance.sql). Default OFF: no fine is ever
  // suggested/applied until an admin enables it in Fee Structures.
  final bool lateFineEnabled;
  final double lateFineAmount;
  final int lateFineGraceDays;

  // Phase 6c: the one configurable grading scale
  // (institution_settings.grading_scale jsonb, added by
  // supabase/phase6c_exams_hifz.sql). Null column / pre-SQL rows read
  // as GradingScale.defaultScale.
  final GradingScale gradingScale;

  const InstitutionSettings({
    required this.institutionName,
    required this.address,
    required this.contactPhone,
    required this.email,
    required this.academicYear,
    required this.isDarkMode,
    required this.language,
    required this.autoBackupEnabled,
    this.lateFineEnabled = false,
    this.lateFineAmount = 0,
    this.lateFineGraceDays = 0,
    this.gradingScale = GradingScale.defaultScale,
  });

  InstitutionSettings copyWith({
    String? institutionName,
    String? address,
    String? contactPhone,
    String? email,
    String? academicYear,
    bool? isDarkMode,
    String? language,
    bool? autoBackupEnabled,
    bool? lateFineEnabled,
    double? lateFineAmount,
    int? lateFineGraceDays,
    GradingScale? gradingScale,
  }) {
    return InstitutionSettings(
      institutionName: institutionName ?? this.institutionName,
      address: address ?? this.address,
      contactPhone: contactPhone ?? this.contactPhone,
      email: email ?? this.email,
      academicYear: academicYear ?? this.academicYear,
      isDarkMode: isDarkMode ?? this.isDarkMode,
      language: language ?? this.language,
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      lateFineEnabled: lateFineEnabled ?? this.lateFineEnabled,
      lateFineAmount: lateFineAmount ?? this.lateFineAmount,
      lateFineGraceDays: lateFineGraceDays ?? this.lateFineGraceDays,
      gradingScale: gradingScale ?? this.gradingScale,
    );
  }

  @override
  List<Object?> get props => [
        institutionName,
        address,
        contactPhone,
        email,
        academicYear,
        isDarkMode,
        language,
        autoBackupEnabled,
        lateFineEnabled,
        lateFineAmount,
        lateFineGraceDays,
        gradingScale,
      ];
}
