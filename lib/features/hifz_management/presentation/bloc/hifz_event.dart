import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

abstract class HifzEvent extends Equatable {
  const HifzEvent();

  @override
  List<Object?> get props => [];
}

class LoadHifzRecords extends HifzEvent {}

class SaveHifzRecordEvent extends HifzEvent {
  final HifzRecord record;
  const SaveHifzRecordEvent(this.record);

  @override
  List<Object?> get props => [record];
}

class DeleteHifzRecordEvent extends HifzEvent {
  final String recordId;
  const DeleteHifzRecordEvent(this.recordId);

  @override
  List<Object?> get props => [recordId];
}
