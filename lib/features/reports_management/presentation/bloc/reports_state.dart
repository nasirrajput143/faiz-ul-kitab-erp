import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

abstract class ReportsState extends Equatable {
  const ReportsState();

  @override
  List<Object?> get props => [];
}

class ReportsInitial extends ReportsState {}

class ReportsLoading extends ReportsState {}

class ReportsLoaded extends ReportsState {
  final List<ReportItem> reports;
  final ReportCategory? activeCategory;

  const ReportsLoaded(this.reports, {this.activeCategory});

  @override
  List<Object?> get props => [reports, activeCategory];
}

class ReportsError extends ReportsState {
  final String message;
  const ReportsError(this.message);

  @override
  List<Object?> get props => [message];
}
