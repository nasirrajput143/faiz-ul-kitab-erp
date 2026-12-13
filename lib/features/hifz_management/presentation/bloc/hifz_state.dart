import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

abstract class HifzState extends Equatable {
  const HifzState();

  @override
  List<Object?> get props => [];
}

class HifzInitial extends HifzState {}

class HifzLoading extends HifzState {}

class HifzRecordsLoaded extends HifzState {
  final List<HifzRecord> records;
  const HifzRecordsLoaded(this.records);

  @override
  List<Object?> get props => [records];
}

class HifzSaveSuccess extends HifzState {
  final String message;
  const HifzSaveSuccess(this.message);

  @override
  List<Object?> get props => [message];
}

class HifzError extends HifzState {
  final String message;
  const HifzError(this.message);

  @override
  List<Object?> get props => [message];
}
