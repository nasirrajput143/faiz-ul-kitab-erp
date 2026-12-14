import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';

enum AppStatus { initial, loading, ready }

class AppState extends Equatable {
  final AppStatus status;
  final ThemeMode themeMode;

  /// Phase 7E: current UI language (persisted, see AppPreferences).
  final AppLanguage language;

  const AppState({
    this.status = AppStatus.initial,
    this.themeMode = ThemeMode.system,
    // First-run default English; main() overrides with the persisted
    // choice before the first frame.
    this.language = AppLanguage.en,
  });

  /// Kept for compatibility with the old field; derived from [language].
  String get locale => language.code;

  AppState copyWith({
    AppStatus? status,
    ThemeMode? themeMode,
    AppLanguage? language,
  }) {
    return AppState(
      status: status ?? this.status,
      themeMode: themeMode ?? this.themeMode,
      language: language ?? this.language,
    );
  }

  @override
  List<Object?> get props => [status, themeMode, language];
}
