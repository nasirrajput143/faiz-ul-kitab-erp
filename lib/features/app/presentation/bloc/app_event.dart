import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';

abstract class AppEvent extends Equatable {
  const AppEvent();

  @override
  List<Object?> get props => [];
}

class AppStarted extends AppEvent {}

class AppThemeModeChanged extends AppEvent {
  final ThemeMode themeMode;
  const AppThemeModeChanged(this.themeMode);

  @override
  List<Object?> get props => [themeMode];
}

class AppLanguageChanged extends AppEvent {
  final AppLanguage language;
  const AppLanguageChanged(this.language);

  @override
  List<Object?> get props => [language];
}
