import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';

abstract class SettingsRemoteDataSource {
  Future<InstitutionSettingsModel> getSettings();
  Future<void> updateSettings(InstitutionSettingsModel settings);
}

class SettingsRemoteDataSourceImpl implements SettingsRemoteDataSource {
  InstitutionSettingsModel _settings = const InstitutionSettingsModel(
    institutionName: 'Jamia Faiz-ul-Kitab Educational Complex (Cloud Synced)',
    address: 'Block A, Madina Town, Lahore, Pakistan',
    contactPhone: '+92 42 35889900',
    email: 'info@faizulkitab.edu.pk',
    academicYear: '1447-1448 AH (2026-2027)',
    isDarkMode: false,
    language: 'Urdu / English',
    autoBackupEnabled: true,
  );

  @override
  Future<InstitutionSettingsModel> getSettings() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return _settings;
  }

  @override
  Future<void> updateSettings(InstitutionSettingsModel settings) async {
    await Future.delayed(const Duration(milliseconds: 150));
    _settings = settings;
  }
}
