import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

abstract class ReportsEvent extends Equatable {
  const ReportsEvent();

  @override
  List<Object?> get props => [];
}

class LoadReportsEvent extends ReportsEvent {}

class FilterReportsByCategoryEvent extends ReportsEvent {
  final ReportCategory? category;
  const FilterReportsByCategoryEvent(this.category);

  @override
  List<Object?> get props => [category];
}
