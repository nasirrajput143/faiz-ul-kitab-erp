import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

abstract class AttendanceEvent extends Equatable {
  const AttendanceEvent();

  @override
  List<Object?> get props => [];
}

class LoadDailyRoster extends AttendanceEvent {
  final DateTime date;
  final String? type; // 'student' or 'staff'
  final String? department;

  const LoadDailyRoster(this.date, {this.type, this.department});

  @override
  List<Object?> get props => [date, type, department];
}

class ToggleAttendanceStatus extends AttendanceEvent {
  final String recordId;
  final AttendanceStatus newStatus;
  final String? personId;

  const ToggleAttendanceStatus({
    required this.recordId,
    required this.newStatus,
    this.personId,
  });

  @override
  List<Object?> get props => [recordId, newStatus, personId];
}

class SubmitAttendanceRoster extends AttendanceEvent {}

class FilterRosterEvent extends AttendanceEvent {
  final String searchQuery;
  final String? department;
  final String? statusFilter;
  final String? classFilter;

  const FilterRosterEvent({
    this.searchQuery = '',
    this.department,
    this.statusFilter,
    this.classFilter,
  });

  @override
  List<Object?> get props =>
      [searchQuery, department, statusFilter, classFilter];
}

class LoadAttendanceHistoryEvent extends AttendanceEvent {
  final String? personId;
  final String? type;
  final String? department;
  final DateTime? startDate;
  final DateTime? endDate;

  const LoadAttendanceHistoryEvent({
    this.personId,
    this.type,
    this.department,
    this.startDate,
    this.endDate,
  });

  @override
  List<Object?> get props => [personId, type, department, startDate, endDate];
}

class LoadMonthlySummaryEvent extends AttendanceEvent {
  final int year;
  final int month;
  final String? department;

  const LoadMonthlySummaryEvent({
    required this.year,
    required this.month,
    this.department,
  });

  @override
  List<Object?> get props => [year, month, department];
}
