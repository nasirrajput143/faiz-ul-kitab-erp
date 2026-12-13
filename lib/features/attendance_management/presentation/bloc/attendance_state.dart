import 'package:equatable/equatable.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

abstract class AttendanceState extends Equatable {
  const AttendanceState();

  @override
  List<Object?> get props => [];
}

class AttendanceInitial extends AttendanceState {}

class AttendanceLoading extends AttendanceState {}

class AttendanceRosterLoaded extends AttendanceState {
  final List<AttendanceRecord> roster;
  final List<AttendanceRecord> displayedRoster;
  final DateTime date;
  final String type;
  final String selectedDepartment;
  final String searchQuery;
  final String statusFilter;
  final String classFilter;

  const AttendanceRosterLoaded({
    required this.roster,
    List<AttendanceRecord>? displayedRoster,
    required this.date,
    this.type = 'student',
    this.selectedDepartment = 'ALL',
    this.searchQuery = '',
    this.statusFilter = 'all',
    this.classFilter = 'ALL',
  }) : displayedRoster = displayedRoster ?? roster;

  int get totalCount => roster.length;
  int get presentCount =>
      roster.where((r) => r.status == AttendanceStatus.present).length;
  int get absentCount =>
      roster.where((r) => r.status == AttendanceStatus.absent).length;
  int get lateCount =>
      roster.where((r) => r.status == AttendanceStatus.late).length;
  int get leaveCount =>
      roster.where((r) => r.status == AttendanceStatus.leave).length;
  double get attendanceRate =>
      totalCount > 0 ? ((presentCount + lateCount) / totalCount * 100) : 0.0;

  AttendanceRosterLoaded copyWith({
    List<AttendanceRecord>? roster,
    List<AttendanceRecord>? displayedRoster,
    DateTime? date,
    String? type,
    String? selectedDepartment,
    String? searchQuery,
    String? statusFilter,
    String? classFilter,
  }) {
    return AttendanceRosterLoaded(
      roster: roster ?? this.roster,
      displayedRoster: displayedRoster ?? this.displayedRoster,
      date: date ?? this.date,
      type: type ?? this.type,
      selectedDepartment: selectedDepartment ?? this.selectedDepartment,
      searchQuery: searchQuery ?? this.searchQuery,
      statusFilter: statusFilter ?? this.statusFilter,
      classFilter: classFilter ?? this.classFilter,
    );
  }

  @override
  List<Object?> get props => [
        roster,
        displayedRoster,
        date,
        type,
        selectedDepartment,
        searchQuery,
        statusFilter,
        classFilter,
      ];
}

class AttendanceSubmitSuccess extends AttendanceState {
  final String message;
  final DateTime? date;

  const AttendanceSubmitSuccess(this.message, {this.date});

  @override
  List<Object?> get props => [message, date];
}

class AttendanceError extends AttendanceState {
  final String message;
  const AttendanceError(this.message);

  @override
  List<Object?> get props => [message];
}

class AttendanceHistoryLoaded extends AttendanceState {
  final List<AttendanceRecord> history;
  final Map<String, dynamic> stats;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? department;

  const AttendanceHistoryLoaded({
    required this.history,
    this.stats = const {},
    this.startDate,
    this.endDate,
    this.department,
  });

  @override
  List<Object?> get props => [history, stats, startDate, endDate, department];
}
