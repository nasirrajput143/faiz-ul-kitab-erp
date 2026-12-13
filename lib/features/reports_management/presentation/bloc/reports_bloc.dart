import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/repositories/reports_repository.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/bloc/reports_event.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/bloc/reports_state.dart';

class ReportsBloc extends Bloc<ReportsEvent, ReportsState> {
  final ReportsRepository repository;

  ReportsBloc({required this.repository}) : super(ReportsInitial()) {
    on<LoadReportsEvent>(_onLoadReports);
    on<FilterReportsByCategoryEvent>(_onFilterReports);
  }

  void _onLoadReports(
      LoadReportsEvent event, Emitter<ReportsState> emit) async {
    emit(ReportsLoading());
    try {
      final reports = await repository.getAvailableReports();
      emit(ReportsLoaded(reports));
    } catch (e) {
      emit(ReportsError('Failed to load reports: ${e.toString()}'));
    }
  }

  void _onFilterReports(
      FilterReportsByCategoryEvent event, Emitter<ReportsState> emit) async {
    emit(ReportsLoading());
    try {
      final reports = await repository.filterReportsByCategory(event.category);
      emit(ReportsLoaded(reports, activeCategory: event.category));
    } catch (e) {
      emit(ReportsError('Failed to filter reports: ${e.toString()}'));
    }
  }
}
