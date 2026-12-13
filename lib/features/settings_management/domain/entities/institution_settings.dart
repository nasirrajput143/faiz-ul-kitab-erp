import 'package:equatable/equatable.dart';

class InstitutionSettings extends Equatable {
  final String institutionName;
  final String address;
  final String contactPhone;
  final String email;
  final String academicYear;
  final bool isDarkMode;
  final String language;
  final bool autoBackupEnabled;

  const InstitutionSettings({
    required this.institutionName,
    required this.address,
    required this.contactPhone,
    required this.email,
    required this.academicYear,
    required this.isDarkMode,
    required this.language,
    required this.autoBackupEnabled,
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
      ];
}
