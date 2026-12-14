import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/datasources/diary_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/datasources/results_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/datasources/calendar_leave_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/leave_application_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/domain/calendar_leave_logic.dart';
import 'package:faiz_ul_kitab/features/exams/data/datasources/exams_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/exams/domain/exam.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_depth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/notices/data/datasources/notices_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/notices/data/models/notice_model.dart';
import 'package:faiz_ul_kitab/features/parent_portal/domain/portal_home_logic.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/timetable/data/datasources/timetable_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';

/// Phase 8A: everything one portal home (parent child view or student
/// self view) shows, loaded section by section.
///
/// Scoping rule: the caller passes exactly one already-resolved
/// [StudentModel] — a linked child from parent_links for parents, the
/// signed-in student's own record for students — and every query below
/// is keyed to that student. RLS enforces the same fence in the
/// database; nothing here ever lists other students.
///
/// Graceful degradation: each section loads independently. A missing
/// table (Phase 6b/6c/7/8 SQL not run yet), an RLS denial, or being
/// offline empties only that section and records a friendly Urdu-first
/// message in [sectionErrors] keyed by section name; the rest of the
/// home still renders.
class PortalHomeData {
  final StudentModel student;
  final List<AttendanceRecordModel> attendance;
  final HifzRecordModel? hifz;
  final List<FeeVoucherModel> vouchers;

  /// Phase 6b fee_payments rows; empty before that SQL runs (the
  /// voucher list above still shows what was paid per voucher).
  final List<FeePayment> payments;
  final List<ExamResultModel> legacyResults;

  /// Published Phase 6c exams/subjects/marks for this student only.
  final List<Exam> publishedExams;
  final List<ExamSubject> publishedSubjects;
  final List<ExamMark> publishedMarks;
  final GradingScale gradingScale;

  final List<StudentDiaryModel> diaries;
  final List<TimetableModel> timetable;
  final List<NoticeModel> notices;
  final List<CalendarEventModel> events;
  final List<LeaveApplicationModel> leaveApplications;

  /// section key -> friendly bilingual message for sections that
  /// failed to load (setup pending / offline / permission).
  final Map<String, String> sectionErrors;

  const PortalHomeData({
    required this.student,
    this.attendance = const [],
    this.hifz,
    this.vouchers = const [],
    this.payments = const [],
    this.legacyResults = const [],
    this.publishedExams = const [],
    this.publishedSubjects = const [],
    this.publishedMarks = const [],
    this.gradingScale = GradingScale.defaultScale,
    this.diaries = const [],
    this.timetable = const [],
    this.notices = const [],
    this.events = const [],
    this.leaveApplications = const [],
    this.sectionErrors = const {},
  });

  PortalAttendanceSummary get attendanceSummary =>
      summarizeAttendance(attendance);

  PortalFeeDuesSummary feeDues(DateTime today) =>
      summarizeFeeDues(vouchers, today: today);

  PortalLatestResult? get latestResult => latestPublishedResult(
        exams: publishedExams,
        subjects: publishedSubjects,
        marks: publishedMarks,
      );
}

abstract class PortalHomeDataSource {
  /// Loads the home sections for [student]. [role] is 'parent' or
  /// 'student' and only steers notice/event audience filtering.
  Future<PortalHomeData> loadForStudent(
    StudentModel student, {
    required String role,
  });
}

class PortalHomeDataSourceImpl implements PortalHomeDataSource {
  final AttendanceRemoteDataSource _attendance;
  final HifzRemoteDataSource _hifz;
  final FinanceRemoteDataSource _finance;
  final FinanceDepthRemoteDataSource _financeDepth;
  final ResultsRemoteDataSource _results;
  final ExamsRemoteDataSource _exams;
  final DiaryRemoteDataSource _diary;
  final TimetableRemoteDataSource _timetable;
  final NoticesRemoteDataSource _notices;
  final CalendarLeaveRemoteDataSource _calendarLeave;

  PortalHomeDataSourceImpl({
    AttendanceRemoteDataSource? attendance,
    HifzRemoteDataSource? hifz,
    FinanceRemoteDataSource? finance,
    FinanceDepthRemoteDataSource? financeDepth,
    ResultsRemoteDataSource? results,
    ExamsRemoteDataSource? exams,
    DiaryRemoteDataSource? diary,
    TimetableRemoteDataSource? timetable,
    NoticesRemoteDataSource? notices,
    CalendarLeaveRemoteDataSource? calendarLeave,
  })  : _attendance = attendance ?? AttendanceRemoteDataSourceImpl(),
        _hifz = hifz ?? HifzRemoteDataSourceImpl(),
        _finance = finance ?? FinanceRemoteDataSourceImpl(),
        _financeDepth = financeDepth ?? FinanceDepthRemoteDataSource(),
        _results = results ?? ResultsRemoteDataSourceImpl(),
        _exams = exams ?? ExamsRemoteDataSourceImpl(),
        _diary = diary ?? DiaryRemoteDataSourceImpl(),
        _timetable = timetable ?? TimetableRemoteDataSourceImpl(),
        _notices = notices ?? NoticesRemoteDataSourceImpl(),
        _calendarLeave = calendarLeave ?? CalendarLeaveRemoteDataSourceImpl();

  /// Student key for datasources that accept id-or-roll: the uuid when
  /// we have one (exact), otherwise the roll number (legacy rows).
  static String _studentKey(StudentModel student) =>
      isUuidValue(student.id) ? student.id : student.rollNumber;

  @override
  Future<PortalHomeData> loadForStudent(
    StudentModel student, {
    required String role,
  }) async {
    final errors = <String, String>{};
    final now = DateTime.now();

    Future<T> section<T>(
      String key,
      Future<T> Function() load,
      T fallback,
    ) async {
      try {
        return await load();
      } catch (e) {
        errors[key] = _sectionMessage(e);
        return fallback;
      }
    }

    // Attendance: last 90 days is the portal card window.
    final attendance = await section(
      'attendance',
      () => _attendance.getAttendanceHistory(
        personId: student.id,
        type: 'student',
        startDate: now.subtract(const Duration(days: 90)),
        endDate: now,
      ),
      const <AttendanceRecordModel>[],
    );

    final hifzRecords = await section(
      'hifz',
      () => _hifz.getHifzRecordsForStudent(_studentKey(student)),
      const <HifzRecordModel>[],
    );

    final vouchers = await section(
      'fees',
      () => _finance.getVouchersForStudent(_studentKey(student)),
      const <FeeVoucherModel>[],
    );

    // Payment history needs Phase 6b fee_payments; before that SQL the
    // section is simply empty and vouchers carry the paid amounts.
    final payments = await section(
      'payments',
      () => _financeDepth.getPayments(studentId: student.id),
      const <FeePayment>[],
    );

    final legacyResults = await section(
      'results',
      () => _results.getResultsForStudent(student.rollNumber),
      const <ExamResultModel>[],
    );

    // Published results only — the datasource filters to published
    // exams and RLS fences parent/student to the same.
    final published = await section(
      'publishedResults',
      () => _exams.getPublishedResultsForStudent(
        rollNumber: student.rollNumber,
        studentId: student.id,
      ),
      (exams: <Exam>[], subjects: <ExamSubject>[], marks: <ExamMark>[]),
    );
    final gradingScale = await section(
      'gradingScale',
      () => _exams.getGradingScale(),
      GradingScale.defaultScale,
    );

    final diaries = await section(
      'diary',
      () => _diary.getDiaryForStudent(student.rollNumber),
      const <StudentDiaryModel>[],
    );

    final timetable = await section(
      'timetable',
      () => _timetable.getTimetableForDepartment(student.gradeOrDepartment),
      const <TimetableModel>[],
    );

    final notices = await section(
      'notices',
      () => _notices.getNoticesForRole(
        role: role,
        department: student.gradeOrDepartment,
      ),
      const <NoticeModel>[],
    );

    // Calendar events + leave need the Phase 7 tables; before that SQL
    // these sections show the Phase 7 setup message, nothing breaks.
    final events = await section(
      'events',
      () => _calendarLeave.getEvents(
        from: now,
        to: DateTime(now.year, now.month + 3, 0),
      ),
      const <CalendarEventModel>[],
    );

    final allLeave = await section(
      'leave',
      () => _calendarLeave.getLeaveApplications(),
      const <LeaveApplicationModel>[],
    );

    return PortalHomeData(
      student: student,
      attendance: attendance,
      hifz: hifzRecords.isNotEmpty ? hifzRecords.first : null,
      vouchers: vouchers,
      payments: payments,
      legacyResults: legacyResults,
      publishedExams: published.exams,
      publishedSubjects: published.subjects,
      publishedMarks: published.marks,
      gradingScale: gradingScale,
      diaries: sortDiaryForPortal(diaries),
      timetable: timetable,
      notices: notices,
      events: events,
      // Belt and braces on top of RLS: only this student's leave.
      leaveApplications: leaveForStudent(allLeave, student.id),
      sectionErrors: errors,
    );
  }

  /// Friendly section message: Phase 8 missing tables name
  /// phase8_daily.sql; other setup exceptions already carry their own
  /// Urdu wording through [friendlyErrorMessage].
  static String _sectionMessage(Object error) {
    if (isPhase8SetupMissing(error)) {
      return '$phase8SetupUrdu\n$phase8SetupEnglish';
    }
    if (isPhase7CalendarLeaveSetupMissing(error)) {
      return '$phase7SetupUrdu\n$phase7SetupEnglish';
    }
    return friendlyErrorMessage(error, action: 'load this section');
  }
}
