import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

abstract class SettingsRepository {
  Future<InstitutionSettings> getSettings();
  Future<void> updateSettings(InstitutionSettings settings);
}
