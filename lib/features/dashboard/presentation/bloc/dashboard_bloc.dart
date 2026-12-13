import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/bloc/dashboard_state.dart';

class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final DashboardRepository repository;

  DashboardBloc({required this.repository}) : super(DashboardInitial()) {
    on<LoadDashboardData>(_onLoadDashboardData);
    on<RefreshDashboardData>(_onRefreshDashboardData);
  }

  void _onLoadDashboardData(
      LoadDashboardData event, Emitter<DashboardState> emit) async {
    emit(DashboardLoading());
    try {
      final stats = await repository.getDashboardStats();
      emit(DashboardLoaded(stats));
    } catch (e) {
      emit(DashboardError('Failed to load dashboard metrics: ${e.toString()}'));
    }
  }

  void _onRefreshDashboardData(
      RefreshDashboardData event, Emitter<DashboardState> emit) async {
    try {
      final stats = await repository.getDashboardStats();
      emit(DashboardLoaded(stats));
    } catch (e) {
      emit(DashboardError('Failed to refresh metrics: ${e.toString()}'));
    }
  }
}
