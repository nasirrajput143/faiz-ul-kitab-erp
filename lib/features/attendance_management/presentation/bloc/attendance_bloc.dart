import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/repositories/attendance_repository.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_event.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/bloc/attendance_state.dart';

class AttendanceBloc extends Bloc<AttendanceEvent, AttendanceState> {
  final AttendanceRepository repository;
  List<AttendanceRecord> _currentRoster = [];
  DateTime _currentDate = DateTime.now();
  String _currentType = 'student';
  String _currentDepartment = 'ALL';
  String _searchQuery = '';
  String _statusFilter = 'all';
  String _classFilter = 'ALL';

  AttendanceBloc({required this.repository}) : super(AttendanceInitial()) {
    on<LoadDailyRoster>(_onLoadDailyRoster);
    on<ToggleAttendanceStatus>(_onToggleAttendanceStatus);
    on<SubmitAttendanceRoster>(_onSubmitAttendanceRoster);
    on<FilterRosterEvent>(_onFilterRosterEvent);
    on<LoadAttendanceHistoryEvent>(_onLoadAttendanceHistory);
    on<LoadMonthlySummaryEvent>(_onLoadMonthlySummary);
  }

  void _onLoadDailyRoster(
      LoadDailyRoster event, Emitter<AttendanceState> emit) async {
    emit(AttendanceLoading());
    try {
      _currentDate = event.date;
      _currentType = event.type ?? _currentType;
      _currentDepartment = event.department ?? _currentDepartment;

      final fetched = await repository.getDailyRoster(
        _currentDate,
        type: _currentType,
        department: _currentDepartment == 'ALL' ? null : _currentDepartment,
      );
      _currentRoster = List<AttendanceRecord>.from(fetched);

      final displayed = _filterList(
        _currentRoster,
        _searchQuery,
        _currentDepartment,
        _statusFilter,
        _classFilter,
      );

      emit(AttendanceRosterLoaded(
        roster: List.unmodifiable(_currentRoster),
        displayedRoster: displayed,
        date: _currentDate,
        type: _currentType,
        selectedDepartment: _currentDepartment,
        searchQuery: _searchQuery,
        statusFilter: _statusFilter,
        classFilter: _classFilter,
      ));
    } catch (e) {
      emit(AttendanceError('Failed to load roster: ${e.toString()}'));
    }
  }

  void _onToggleAttendanceStatus(
      ToggleAttendanceStatus event, Emitter<AttendanceState> emit) {
    final index = _currentRoster.indexWhere((r) =>
        (r.id.isNotEmpty && r.id == event.recordId) ||
        (event.personId != null && r.personId == event.personId) ||
        r.id == event.recordId);

    if (index != -1) {
      _currentRoster[index] =
          _currentRoster[index].copyWith(status: event.newStatus);

      final displayed = _filterList(
        _currentRoster,
        _searchQuery,
        _currentDepartment,
        _statusFilter,
        _classFilter,
      );

      emit(AttendanceRosterLoaded(
        roster: List.from(_currentRoster),
        displayedRoster: displayed,
        date: _currentDate,
        type: _currentType,
        selectedDepartment: _currentDepartment,
        searchQuery: _searchQuery,
        statusFilter: _statusFilter,
        classFilter: _classFilter,
      ));
    }
  }

  void _onSubmitAttendanceRoster(
      SubmitAttendanceRoster event, Emitter<AttendanceState> emit) async {
    emit(AttendanceLoading());
    try {
      await repository.submitAttendance(_currentRoster);
      emit(AttendanceSubmitSuccess(
        'Daily attendance saved successfully!',
        date: _currentDate,
      ));

      // After notifying success, restore roster view with updated records
      final displayed = _filterList(
        _currentRoster,
        _searchQuery,
        _currentDepartment,
        _statusFilter,
        _classFilter,
      );

      emit(AttendanceRosterLoaded(
        roster: List.from(_currentRoster),
        displayedRoster: displayed,
        date: _currentDate,
        type: _currentType,
        selectedDepartment: _currentDepartment,
        searchQuery: _searchQuery,
        statusFilter: _statusFilter,
        classFilter: _classFilter,
      ));
    } catch (e) {
      emit(AttendanceError('Failed to submit attendance: ${e.toString()}'));
    }
  }

  void _onFilterRosterEvent(
      FilterRosterEvent event, Emitter<AttendanceState> emit) {
    _searchQuery = event.searchQuery;
    if (event.department != null) _currentDepartment = event.department!;
    if (event.statusFilter != null) _statusFilter = event.statusFilter!;
    if (event.classFilter != null) _classFilter = event.classFilter!;

    final displayed = _filterList(
      _currentRoster,
      _searchQuery,
      _currentDepartment,
      _statusFilter,
      _classFilter,
    );

    emit(AttendanceRosterLoaded(
      roster: List.from(_currentRoster),
      displayedRoster: displayed,
      date: _currentDate,
      type: _currentType,
      selectedDepartment: _currentDepartment,
      searchQuery: _searchQuery,
      statusFilter: _statusFilter,
      classFilter: _classFilter,
    ));
  }

  void _onLoadAttendanceHistory(
      LoadAttendanceHistoryEvent event, Emitter<AttendanceState> emit) async {
    emit(AttendanceLoading());
    try {
      final history = await repository.getAttendanceHistory(
        personId: event.personId,
        type: event.type,
        department: event.department,
        startDate: event.startDate,
        endDate: event.endDate,
      );

      int present = 0;
      int absent = 0;
      int lateCount = 0;
      int leave = 0;

      for (final r in history) {
        switch (r.status) {
          case AttendanceStatus.present:
            present++;
            break;
          case AttendanceStatus.absent:
            absent++;
            break;
          case AttendanceStatus.late:
            lateCount++;
            break;
          case AttendanceStatus.leave:
            leave++;
            break;
        }
      }

      final total = history.length;
      final rate = total > 0 ? ((present + lateCount) / total * 100) : 0.0;

      final stats = {
        'total': total,
        'present': present,
        'absent': absent,
        'late': lateCount,
        'leave': leave,
        'rate': rate,
      };

      emit(AttendanceHistoryLoaded(
        history: history,
        stats: stats,
        startDate: event.startDate,
        endDate: event.endDate,
        department: event.department,
      ));
    } catch (e) {
      emit(AttendanceError('Failed to load history: ${e.toString()}'));
    }
  }

  void _onLoadMonthlySummary(
      LoadMonthlySummaryEvent event, Emitter<AttendanceState> emit) async {
    emit(AttendanceLoading());
    try {
      final stats = await repository.getMonthlyAttendanceStats(
        year: event.year,
        month: event.month,
        department: event.department,
      );

      final startDate = DateTime(event.year, event.month, 1);
      final endDate = DateTime(event.year, event.month + 1, 0, 23, 59, 59);

      final history = await repository.getAttendanceHistory(
        department: event.department,
        startDate: startDate,
        endDate: endDate,
      );

      emit(AttendanceHistoryLoaded(
        history: history,
        stats: stats,
        startDate: startDate,
        endDate: endDate,
        department: event.department,
      ));
    } catch (e) {
      emit(AttendanceError('Failed to load monthly summary: ${e.toString()}'));
    }
  }

  List<AttendanceRecord> _filterList(
    List<AttendanceRecord> list,
    String query,
    String dept,
    String status,
    String grade,
  ) {
    return list.where((record) {
      // 1. Search Query (Name or Roll/Employee Number)
      if (query.isNotEmpty) {
        final q = query.toLowerCase().trim();
        final nameMatch = record.name.toLowerCase().contains(q);
        final rollMatch = record.rollOrEmployeeNumber.toLowerCase().contains(q);
        if (!nameMatch && !rollMatch) return false;
      }

      // 2. Department Filter
      if (dept != 'ALL' && dept.isNotEmpty) {
        if (!record.departmentOrGrade
            .toLowerCase()
            .contains(dept.toLowerCase())) {
          return false;
        }
      }

      // 3. Class / Grade Filter
      if (grade != 'ALL' && grade.isNotEmpty) {
        if (!record.departmentOrGrade
            .toLowerCase()
            .contains(grade.toLowerCase())) {
          return false;
        }
      }

      // 4. Status Filter
      if (status != 'all' && status.isNotEmpty) {
        if (record.status.name.toLowerCase() != status.toLowerCase()) {
          return false;
        }
      }

      return true;
    }).toList();
  }
}
