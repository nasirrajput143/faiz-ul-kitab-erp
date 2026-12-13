import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

/// Honest defaults used when the `institution_settings` table has no row
/// yet (and as the starting state of the in-memory local store in tests).
///
/// Phase 2: no fake address/phone/email. Empty fields stay empty until an
/// admin saves real values from the Settings page.
const InstitutionSettingsModel defaultInstitutionSettings =
    InstitutionSettingsModel(
  institutionName: 'Faiz-ul-Kitab Madrasa',
  address: '',
  contactPhone: '',
  email: '',
  academicYear: '1447-1448 AH',
  isDarkMode: false,
  language: 'Urdu / English',
  autoBackupEnabled: false,
);

class InstitutionSettingsModel extends InstitutionSettings {
  const InstitutionSettingsModel({
    required super.institutionName,
    required super.address,
    required super.contactPhone,
    required super.email,
    required super.academicYear,
    required super.isDarkMode,
    required super.language,
    required super.autoBackupEnabled,
    super.lateFineEnabled,
    super.lateFineAmount,
    super.lateFineGraceDays,
    super.gradingScale,
  });

  factory InstitutionSettingsModel.fromJson(Map<String, dynamic> json) {
    return InstitutionSettingsModel(
      institutionName: json['institution_name'] as String? ??
          defaultInstitutionSettings.institutionName,
      address: json['address'] as String? ?? '',
      contactPhone: json['contact_phone'] as String? ?? '',
      email: json['email'] as String? ?? '',
      academicYear: json['academic_year'] as String? ??
          defaultInstitutionSettings.academicYear,
      isDarkMode: json['is_dark_mode'] as bool? ?? false,
      language:
          json['language'] as String? ?? defaultInstitutionSettings.language,
      autoBackupEnabled: json['auto_backup_enabled'] as bool? ?? false,
      // Phase 6b columns; absent pre-SQL -> disabled/0 defaults.
      lateFineEnabled: json['late_fine_enabled'] as bool? ?? false,
      lateFineAmount: (json['late_fine_amount'] as num?)?.toDouble() ?? 0.0,
      lateFineGraceDays: (json['late_fine_grace_days'] as num?)?.toInt() ?? 0,
      // Phase 6c column; absent/null/invalid pre-SQL -> default scale.
      gradingScale: GradingScale.fromJson(json['grading_scale']),
    );
  }

  /// NOTE: late-fine columns are deliberately NOT in [toJson] /
  /// [toSupabaseJson]: saving institution settings must keep working
  /// before supabase/phase6b_finance.sql runs. The finance depth
  /// datasource updates those three columns separately. The Phase 6c
  /// grading_scale column is likewise excluded; the exams datasource
  /// updates it separately.
  Map<String, dynamic> toJson() {
    return {
      'institution_name': institutionName,
      'address': address,
      'contact_phone': contactPhone,
      'email': email,
      'academic_year': academicYear,
      'is_dark_mode': isDarkMode,
      'language': language,
      'auto_backup_enabled': autoBackupEnabled,
    };
  }

  /// Payload for the Supabase `institution_settings` table. The column
  /// names already match [toJson]; `id` is intentionally omitted so an
  /// insert lets Postgres generate it and an update never rewrites it.
  Map<String, dynamic> toSupabaseJson() => toJson();
}
