class RouteNames {
  static const String login = 'login';
  static const String loginPath = '/login';
  static const String home = 'home';
  static const String homePath = '/';
  static const String dashboard = 'dashboard';
  static const String dashboardPath = '/dashboard';

  // Student Management Routes
  static const String studentsList = 'studentsList';
  static const String studentsListPath = '/students';

  static const String studentProfile = 'studentProfile';
  static const String studentProfilePath = '/students/:id';

  static const String studentAdmission = 'studentAdmission';
  static const String studentAdmissionPath = '/students/new';

  // Finance & Accounting Routes
  static const String financeOverview = 'financeOverview';
  static const String financeOverviewPath = '/finance';

  static const String collectFee = 'collectFee';
  static const String collectFeePath = '/finance/collect-fee';

  static const String feeVouchers = 'feeVouchers';
  static const String feeVouchersPath = '/finance/vouchers';

  static const String expenseLedger = 'expenseLedger';
  static const String expenseLedgerPath = '/finance/expenses';

  // Attendance Management Routes
  static const String markAttendance = 'markAttendance';
  static const String markAttendancePath = '/attendance/mark';

  static const String attendanceSummary = 'attendanceSummary';
  static const String attendanceSummaryPath = '/attendance/summary';

  // Hifz Department Routes
  static const String hifzRecord = 'hifzRecord';
  static const String hifzRecordPath = '/hifz/record';

  static const String hifzProgress = 'hifzProgress';
  static const String hifzProgressPath = '/hifz/progress';

  // Teacher & Staff Management Routes
  static const String teachersList = 'teachersList';
  static const String teachersListPath = '/teachers';

  static const String teacherOnboarding = 'teacherOnboarding';
  static const String teacherOnboardingPath = '/teachers/new';

  static const String teacherProfile = 'teacherProfile';
  static const String teacherProfilePath = '/teachers/:id';

  // Reports & Analytics Routes
  static const String reportsOverview = 'reportsOverview';
  static const String reportsOverviewPath = '/reports';

  static const String reportDetail = 'reportDetail';
  static const String reportDetailPath = '/reports/detail';

  // Settings & Institution Profile Routes
  static const String settings = 'settings';
  static const String settingsPath = '/settings';

  // Admin-only user account management (create teacher/parent/student
  // logins). Guarded to the admin role in AppRouter.
  static const String userAccounts = 'userAccounts';
  static const String userAccountsPath = '/settings/accounts';

  // Portal Landing Routes
  static const String teacherPortal = 'teacherPortal';
  static const String teacherPortalPath = '/teacher/portal';

  static const String teacherRoster = 'teacherRoster';
  static const String teacherRosterPath = '/teacher/roster';

  static const String teacherSchedule = 'teacherSchedule';
  static const String teacherSchedulePath = '/teacher/schedule';

  static const String studentPortal = 'studentPortal';
  static const String studentPortalPath = '/student/portal';

  static const String parentPortal = 'parentPortal';
  static const String parentPortalPath = '/parent/portal';

  // Academic Results, Performance & Diary Routes
  static const String academicResults = 'academicResults';
  static const String academicResultsPath = '/academics/results';

  static const String resultEntry = 'resultEntry';
  static const String resultEntryPath = '/academics/results/entry';

  static const String academicPerformance = 'academicPerformance';
  static const String academicPerformancePath = '/academics/performance';

  static const String studentDiary = 'studentDiary';
  static const String studentDiaryPath = '/academics/diary';

  static const String teacherDiaryManage = 'teacherDiaryManage';
  static const String teacherDiaryManagePath = '/academics/diary/manage';

  // Timetable & Schedule Routes
  static const String timetableSchedule = 'timetableSchedule';
  static const String timetableSchedulePath = '/academics/timetable';

  static const String timetableManagement = 'timetableManagement';
  static const String timetableManagementPath = '/academics/timetable/manage';

  // Communication & Notices Routes
  static const String notices = 'notices';
  static const String noticesPath = '/notices';

  static const String noticeManage = 'noticeManage';
  static const String noticeManagePath = '/notices/manage';

  // System Release & Health Routes
  static const String releaseStatus = 'releaseStatus';
  static const String releaseStatusPath = '/release';
}
