import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';

void main() {
  late SettingsRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = SettingsRemoteDataSourceImpl();
  });

  test('should return default settings from remote data source', () async {
    final result = await remoteDataSource.getSettings();
    expect(result.institutionName, contains('Jamia Faiz-ul-Kitab'));
    expect(result.isDarkMode, isFalse);
  });

  test('should update settings in remote data source', () async {
    const newModel = InstitutionSettingsModel(
      institutionName: 'Updated Jamia',
      address: 'New Address',
      contactPhone: '+92 111',
      email: 'new@email.com',
      academicYear: '2026',
      isDarkMode: true,
      language: 'English',
      autoBackupEnabled: false,
    );

    await remoteDataSource.updateSettings(newModel);
    final result = await remoteDataSource.getSettings();

    expect(result.institutionName, equals('Updated Jamia'));
    expect(result.isDarkMode, isTrue);
  });
}
