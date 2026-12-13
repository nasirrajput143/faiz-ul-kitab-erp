import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_local_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';

/// Phase 2: the remote datasource reads/writes the real Supabase
/// `institution_settings` table and no longer serves hardcoded demo
/// settings. Without an initialized Supabase client every call must fail
/// loudly instead of silently returning fake data.
void main() {
  late SettingsRemoteDataSourceImpl remoteDataSource;

  setUp(() {
    remoteDataSource = SettingsRemoteDataSourceImpl();
  });

  test('getSettings throws when Supabase is not initialized (no demo fallback)',
      () async {
    expect(
      () => remoteDataSource.getSettings(),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });

  test('updateSettings throws when Supabase is not initialized', () async {
    expect(
      () => remoteDataSource.updateSettings(defaultInstitutionSettings),
      throwsA(predicate(
          (e) => e.toString().contains('Supabase is not initialized'))),
    );
  });

  test('default settings are honest (no fake address/phone/email)', () {
    expect(defaultInstitutionSettings.institutionName,
        equals('Faiz-ul-Kitab Madrasa'));
    expect(defaultInstitutionSettings.address, isEmpty);
    expect(defaultInstitutionSettings.contactPhone, isEmpty);
    expect(defaultInstitutionSettings.email, isEmpty);
    expect(defaultInstitutionSettings.academicYear, equals('1447-1448 AH'));
    expect(defaultInstitutionSettings.isDarkMode, isFalse);
    expect(defaultInstitutionSettings.language, equals('Urdu / English'));
    expect(defaultInstitutionSettings.autoBackupEnabled, isFalse);
  });

  test('toSupabaseJson matches institution_settings columns, without id', () {
    final json = defaultInstitutionSettings.toSupabaseJson();
    expect(
        json.keys,
        containsAll(<String>[
          'institution_name',
          'address',
          'contact_phone',
          'email',
          'academic_year',
          'is_dark_mode',
          'language',
          'auto_backup_enabled',
        ]));
    expect(json.containsKey('id'), isFalse);
  });

  test('local store starts from defaults and is seedable/updatable', () async {
    final local = SettingsLocalDataSourceImpl();
    expect(await local.getSettings(), equals(defaultInstitutionSettings));

    const seeded = InstitutionSettingsModel(
      institutionName: 'Seeded Madrasa',
      address: '',
      contactPhone: '',
      email: '',
      academicYear: '1447-1448 AH',
      isDarkMode: true,
      language: 'Urdu / English',
      autoBackupEnabled: false,
    );
    final seededLocal = SettingsLocalDataSourceImpl(initialSettings: seeded);
    expect((await seededLocal.getSettings()).institutionName,
        equals('Seeded Madrasa'));

    await seededLocal.updateSettings(defaultInstitutionSettings);
    expect((await seededLocal.getSettings()).institutionName,
        equals('Faiz-ul-Kitab Madrasa'));
  });
}
