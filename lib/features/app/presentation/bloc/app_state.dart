import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

enum AppStatus { initial, loading, ready }

class AppState extends Equatable {
  final AppStatus status;
  final ThemeMode themeMode;
  final String locale;

  const AppState({
    this.status = AppStatus.initial,
    this.themeMode = ThemeMode.system,
    this.locale = 'ur',
  });

  AppState copyWith({
    AppStatus? status,
    ThemeMode? themeMode,
    String? locale,
  }) {
    return AppState(
      status: status ?? this.status,
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
    );
  }

  @override
  List<Object?> get props => [status, themeMode, locale];
}
