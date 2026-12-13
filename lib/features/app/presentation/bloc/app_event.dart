import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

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
