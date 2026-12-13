import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/datasources/settings_local_datasource.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/repositories/settings_repository_impl.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_bloc.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_event.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_state.dart';

void main() {
  late SettingsBloc settingsBloc;
  late SettingsRepositoryImpl repository;

  setUp(() {
    repository = SettingsRepositoryImpl(
      localDataSource: SettingsLocalDataSourceImpl(),
    );
    settingsBloc = SettingsBloc(repository: repository);
  });

  tearDown(() {
    settingsBloc.close();
  });

  test('initial state should be SettingsInitial', () {
    expect(settingsBloc.state, equals(SettingsInitial()));
  });

  test('should emit [SettingsLoading, SettingsLoaded] when LoadSettingsEvent is added', () async {
    final expectedStates = [
      SettingsLoading(),
      isA<SettingsLoaded>().having(
        (state) => state.settings.institutionName,
        'institution name',
        contains('Jamia Faiz-ul-Kitab'),
      ),
    ];

    expectLater(settingsBloc.stream, emitsInOrder(expectedStates));

    settingsBloc.add(LoadSettingsEvent());
  });

  test('should update settings and emit SettingsUpdateSuccess', () async {
    const newSettings = InstitutionSettings(
      institutionName: 'Jamia Faiz-ul-Kitab',
      address: 'New Campus',
      contactPhone: '+92 42 111',
      email: 'info@test.com',
      academicYear: '2026',
      isDarkMode: true,
      language: 'English',
      autoBackupEnabled: true,
    );

    final expectedStates = [
      SettingsLoading(),
      isA<SettingsUpdateSuccess>(),
    ];

    expectLater(settingsBloc.stream, emitsInOrder(expectedStates));

    settingsBloc.add(const UpdateSettingsEvent(newSettings));
  });
}
