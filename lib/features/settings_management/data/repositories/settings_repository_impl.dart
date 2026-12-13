import 'package:faiz_ul_kitab/core/network/network_info.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_local_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/repositories/settings_repository.dart';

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
    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        final remoteSettings = await remoteDataSource!.getSettings();
        await localDataSource.updateSettings(remoteSettings);
        return remoteSettings;
      } catch (_) {
        return await localDataSource.getSettings();
      }
    }
    return await localDataSource.getSettings();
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

    final isOnline = await networkInfo?.isConnected ?? false;
    if (isOnline && remoteDataSource != null) {
      try {
        await remoteDataSource!.updateSettings(model);
      } catch (_) {}
    }
    await localDataSource.updateSettings(model);
  }
}
