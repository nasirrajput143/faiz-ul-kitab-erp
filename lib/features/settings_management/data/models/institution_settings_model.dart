import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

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
  });

  factory InstitutionSettingsModel.fromJson(Map<String, dynamic> json) {
    return InstitutionSettingsModel(
      institutionName: json['institution_name'] as String? ?? 'Faiz-ul-Kitab Madrasa',
      address: json['address'] as String? ?? 'Main Campus, Sector 4, City',
      contactPhone: json['contact_phone'] as String? ?? '+92 42 111 222 333',
      email: json['email'] as String? ?? 'admin@faizulkitab.edu.pk',
      academicYear: json['academic_year'] as String? ?? '1447-1448 AH (2026)',
      isDarkMode: json['is_dark_mode'] as bool? ?? false,
      language: json['language'] as String? ?? 'English / Urdu',
      autoBackupEnabled: json['auto_backup_enabled'] as bool? ?? true,
    );
  }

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
}
