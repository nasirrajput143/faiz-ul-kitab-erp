import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/features/system_release/domain/repositories/release_repository.dart';
import 'package:faiz_ul_kitab/features/system_release/presentation/bloc/release_event.dart';
import 'package:faiz_ul_kitab/features/system_release/presentation/bloc/release_state.dart';

class ReleaseBloc extends Bloc<ReleaseEvent, ReleaseState> {
  final ReleaseRepository repository;

  ReleaseBloc({required this.repository}) : super(ReleaseInitial()) {
    on<LoadReleaseStatusEvent>(_onLoadReleaseStatus);
    on<RunSystemDiagnosticEvent>(_onRunSystemDiagnostic);
  }

  void _onLoadReleaseStatus(
      LoadReleaseStatusEvent event, Emitter<ReleaseState> emit) async {
    emit(ReleaseLoading());
    try {
      final status = await repository.getReleaseStatus();
      emit(ReleaseLoaded(status));
    } catch (e) {
      emit(ReleaseError('Failed to load release status: ${e.toString()}'));
    }
  }

  void _onRunSystemDiagnostic(
      RunSystemDiagnosticEvent event, Emitter<ReleaseState> emit) async {
    emit(ReleaseLoading());
    try {
      final status = await repository.runSystemDiagnostic();
      emit(ReleaseLoaded(status));
    } catch (e) {
      emit(ReleaseError('Failed to run diagnostics: ${e.toString()}'));
    }
  }
}
