import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_event.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_state.dart';

/// App-wide theme + language (Phase 7E: both persisted in
/// shared_preferences via AppPreferences and restored in main() before
/// runApp, so there is no flash of the wrong theme/language).
class AppBloc extends Bloc<AppEvent, AppState> {
  AppBloc({
    ThemeMode initialThemeMode = ThemeMode.system,
    AppLanguage initialLanguage = AppLanguage.en,
  }) : super(AppState(
          themeMode: initialThemeMode,
          language: initialLanguage,
        )) {
    on<AppStarted>(_onAppStarted);
    on<AppThemeModeChanged>(_onAppThemeModeChanged);
    on<AppLanguageChanged>(_onAppLanguageChanged);
  }

  void _onAppStarted(AppStarted event, Emitter<AppState> emit) async {
    emit(state.copyWith(status: AppStatus.loading));
    // Foundation initialization tasks (if any)
    emit(state.copyWith(status: AppStatus.ready));
  }

  void _onAppThemeModeChanged(
      AppThemeModeChanged event, Emitter<AppState> emit) {
    emit(state.copyWith(themeMode: event.themeMode));
    // Fire-and-forget persistence; a prefs failure must not break the UI.
    AppPreferences.saveThemeMode(event.themeMode).catchError((_) {});
  }

  void _onAppLanguageChanged(AppLanguageChanged event, Emitter<AppState> emit) {
    emit(state.copyWith(language: event.language));
    AppPreferences.saveLanguage(event.language).catchError((_) {});
  }
}
