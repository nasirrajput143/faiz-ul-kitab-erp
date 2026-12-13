import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';

abstract class SettingsLocalDataSource {
  Future<InstitutionSettingsModel> getSettings();
  Future<void> updateSettings(InstitutionSettingsModel settings);
}

/// In-memory settings store with NO seed/demo data.
///
/// Phase 2: the app reads settings from Supabase. This local store only
/// exists for tests and for repository constructions without a remote
/// datasource; it starts from [defaultInstitutionSettings] so demo
/// address/phone values can never leak into the real app. Tests may pass
/// [initialSettings] to seed it explicitly.
class SettingsLocalDataSourceImpl implements SettingsLocalDataSource {
  InstitutionSettingsModel _settings;

  SettingsLocalDataSourceImpl({
    InstitutionSettingsModel initialSettings = defaultInstitutionSettings,
  }) : _settings = initialSettings;

  @override
  Future<InstitutionSettingsModel> getSettings() async {
    return _settings;
  }

  @override
  Future<void> updateSettings(InstitutionSettingsModel settings) async {
    _settings = settings;
  }
}
