import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_local_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/repositories/settings_repository.dart';

/// Phase 2: when a remote datasource is present it is the only source of
/// truth and its errors propagate to the UI. The local store is used only
/// when no remote datasource was provided (tests). Previously every
/// remote failure silently fell back to demo settings, and a failed save
/// was swallowed entirely.
class SettingsRepositoryImpl implements SettingsRepository {
  final SettingsLocalDataSource localDataSource;
  final SettingsRemoteDataSource? remoteDataSource;
  final NetworkInfo? networkInfo;

  SettingsRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.networkInfo,
  });

  @override
  Future<InstitutionSettings> getSettings() async {
    if (remoteDataSource != null) {
      return remoteDataSource!.getSettings();
    }
    return localDataSource.getSettings();
  }

  @override
  Future<void> updateSettings(InstitutionSettings settings) async {
    final model = InstitutionSettingsModel(
      institutionName: settings.institutionName,
      address: settings.address,
      contactPhone: settings.contactPhone,
      email: settings.email,
      academicYear: settings.academicYear,
      isDarkMode: settings.isDarkMode,
      language: settings.language,
      autoBackupEnabled: settings.autoBackupEnabled,
    );

    if (remoteDataSource != null) {
      await remoteDataSource!.updateSettings(model);
      return;
    }
    await localDataSource.updateSettings(model);
  }
}
