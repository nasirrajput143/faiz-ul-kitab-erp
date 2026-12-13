import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/settings_management/domain/entities/institution_settings.dart';

abstract class SettingsEvent extends Equatable {
  const SettingsEvent();

  @override
  List<Object?> get props => [];
}

class LoadSettingsEvent extends SettingsEvent {}

class UpdateSettingsEvent extends SettingsEvent {
  final InstitutionSettings settings;
  const UpdateSettingsEvent(this.settings);

  @override
  List<Object?> get props => [settings];
}
