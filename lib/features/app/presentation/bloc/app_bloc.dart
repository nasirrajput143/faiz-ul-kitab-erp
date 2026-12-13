import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_event.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_state.dart';

class AppBloc extends Bloc<AppEvent, AppState> {
  AppBloc() : super(const AppState()) {
    on<AppStarted>(_onAppStarted);
    on<AppThemeModeChanged>(_onAppThemeModeChanged);
  }

  void _onAppStarted(AppStarted event, Emitter<AppState> emit) async {
    emit(state.copyWith(status: AppStatus.loading));
    // Foundation initialization tasks (if any)
    emit(state.copyWith(status: AppStatus.ready));
  }

  void _onAppThemeModeChanged(
      AppThemeModeChanged event, Emitter<AppState> emit) {
    emit(state.copyWith(themeMode: event.themeMode));
  }
}
