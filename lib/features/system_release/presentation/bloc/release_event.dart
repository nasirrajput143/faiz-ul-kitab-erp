import 'package:equatable/equatable.dart';

abstract class ReleaseEvent extends Equatable {
  const ReleaseEvent();

  @override
  List<Object?> get props => [];
}

class LoadReleaseStatusEvent extends ReleaseEvent {}

class RunSystemDiagnosticEvent extends ReleaseEvent {}
