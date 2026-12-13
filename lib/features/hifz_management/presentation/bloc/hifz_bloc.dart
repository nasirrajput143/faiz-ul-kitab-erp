import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/repositories/hifz_repository.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_event.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/bloc/hifz_state.dart';

class HifzBloc extends Bloc<HifzEvent, HifzState> {
  final HifzRepository repository;

  HifzBloc({required this.repository}) : super(HifzInitial()) {
    on<LoadHifzRecords>(_onLoadHifzRecords);
    on<SaveHifzRecordEvent>(_onSaveHifzRecord);
    on<DeleteHifzRecordEvent>(_onDeleteHifzRecord);
  }

  void _onLoadHifzRecords(
      LoadHifzRecords event, Emitter<HifzState> emit) async {
    emit(HifzLoading());
    try {
      final records = await repository.getHifzRecords();
      emit(HifzRecordsLoaded(records));
    } catch (e) {
      emit(HifzError('Failed to load Hifz records: ${e.toString()}'));
    }
  }

  void _onSaveHifzRecord(
      SaveHifzRecordEvent event, Emitter<HifzState> emit) async {
    emit(HifzLoading());
    try {
      await repository.saveHifzRecord(event.record);
      emit(const HifzSaveSuccess('Daily Hifz record saved successfully!'));
    } on HifzRemarksNotSavedException catch (e) {
      // Record saved; only remarks were dropped (Phase 3 SQL pending).
      emit(HifzSaveSuccess(e.message));
    } on HifzStructuredNotSavedException catch (e) {
      // Record saved; only structured details were dropped
      // (Phase 6c SQL pending).
      emit(HifzSaveSuccess(e.message));
    } catch (e) {
      emit(HifzError('Failed to save Hifz record: ${e.toString()}'));
    }
  }

  void _onDeleteHifzRecord(
      DeleteHifzRecordEvent event, Emitter<HifzState> emit) async {
    emit(HifzLoading());
    try {
      await repository.deleteHifzRecord(event.recordId);
      final records = await repository.getHifzRecords();
      emit(HifzRecordsLoaded(records));
    } catch (e) {
      emit(HifzError('Failed to delete Hifz record: ${e.toString()}'));
    }
  }
}
