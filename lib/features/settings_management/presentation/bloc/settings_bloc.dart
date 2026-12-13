import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/repositories/settings_repository.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_event.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/bloc/settings_state.dart';

class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  final SettingsRepository repository;

  SettingsBloc({required this.repository}) : super(SettingsInitial()) {
    on<LoadSettingsEvent>(_onLoadSettings);
    on<UpdateSettingsEvent>(_onUpdateSettings);
  }

  void _onLoadSettings(
      LoadSettingsEvent event, Emitter<SettingsState> emit) async {
    emit(SettingsLoading());
    try {
      final settings = await repository.getSettings();
      emit(SettingsLoaded(settings));
    } catch (e) {
      emit(SettingsError('Failed to load settings: ${e.toString()}'));
    }
  }

  void _onUpdateSettings(
      UpdateSettingsEvent event, Emitter<SettingsState> emit) async {
    emit(SettingsLoading());
    try {
      await repository.updateSettings(event.settings);
      emit(const SettingsUpdateSuccess('System settings updated successfully!'));
    } catch (e) {
      emit(SettingsError('Failed to update settings: ${e.toString()}'));
    }
  }
}
