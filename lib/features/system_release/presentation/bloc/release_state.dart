import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/system_release/domain/entities/system_release_status.dart';

abstract class ReleaseState extends Equatable {
  const ReleaseState();

  @override
  List<Object?> get props => [];
}

class ReleaseInitial extends ReleaseState {}

class ReleaseLoading extends ReleaseState {}

class ReleaseLoaded extends ReleaseState {
  final SystemReleaseStatus status;
  const ReleaseLoaded(this.status);

  @override
  List<Object?> get props => [status];
}

class ReleaseError extends ReleaseState {
  final String message;
  const ReleaseError(this.message);

  @override
  List<Object?> get props => [message];
}
