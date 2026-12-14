class RouteNames {
  static const String login = 'login';
  static const String loginPath = '/login';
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

  // Phase 6b finance depth + payroll + donations. All under /finance,
  // so only admin/principal/accountant reach them (router role gate);
  // payroll manage actions are further gated in the pages + RLS
  // (accountant read-only).
  static const String feeStructures = 'feeStructures';
  static const String feeStructuresPath = '/finance/structures';

  static const String concessions = 'concessions';
  static const String concessionsPath = '/finance/concessions';

  static const String duesAgeing = 'duesAgeing';
  static const String duesAgeingPath = '/finance/dues';

  static const String paymentHistory = 'paymentHistory';
  static const String paymentHistoryPath = '/finance/payments';

  static const String donations = 'donations';
  static const String donationsPath = '/finance/donations';

  static const String payroll = 'payroll';
  static const String payrollPath = '/finance/payroll';

  static const String salaryProfiles = 'salaryProfiles';
  static const String salaryProfilesPath = '/finance/salary-profiles';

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

  // Phase 6a structure: classes/sections/subjects/years/promotion.
  // Under /academics so teachers can read it; manage actions are
  // admin/principal-gated in the page (and by RLS).
  static const String structureManagement = 'structureManagement';
  static const String structureManagementPath = '/academics/structure';

  // Phase 6c exams depth. Under /academics so teachers reach it
  // (marks entry); parent/student route gate does not include it —
  // they see published results inside their portals/results page.
  static const String exams = 'exams';
  static const String examsPath = '/academics/exams';

  // Phase 6c Hifz student progress (target/trend/completion/sanad).
  // Under /hifz so teacher + parent/student read paths keep working;
  // completion actions are admin/principal-gated in the page + RLS.
  static const String hifzStudentProgress = 'hifzStudentProgress';
  static const String hifzStudentProgressPath = '/hifz/student';

  // Communication & Notices Routes
  static const String notices = 'notices';
  static const String noticesPath = '/notices';

  static const String noticeManage = 'noticeManage';
  static const String noticeManagePath = '/notices/manage';

  // Phase 7: calendar & leave (all roles except accountant for leave).
  static const String calendar = 'calendar';
  static const String calendarPath = '/calendar';

  static const String leaveApplications = 'leaveApplications';
  static const String leaveApplicationsPath = '/leave';

  // Phase 7 data tools + audit, under /settings. Import: admin/principal.
  // Backup: admin only. Audit log: admin/principal. Enforced in
  // AppRouter._isPathAllowedForRole and again by RLS.
  static const String dataImport = 'dataImport';
  static const String dataImportPath = '/settings/import';

  static const String backupExport = 'backupExport';
  static const String backupExportPath = '/settings/backup';

  static const String auditLog = 'auditLog';
  static const String auditLogPath = '/settings/audit';

  // Phase 8: library (catalog + issue/return). All roles may open
  // it; manage actions are admin/principal/teacher in page + RLS,
  // student/parent see their own loans.
  static const String library = 'library';
  static const String libraryPath = '/library';

  // Phase 8 B+C admissions pipeline. Admin/principal only (enforced
  // in AppRouter._isPathAllowedForRole and again by RLS); accountant
  // is deliberately excluded.
  static const String admissions = 'admissions';
  static const String admissionsPath = '/admissions';

  // Phase 8E Reminder Center. Admin/principal only (enforced in
  // AppRouter._isPathAllowedForRole, again in the page, and by RLS);
  // accountant is deliberately excluded.
  static const String reminders = 'reminders';
  static const String remindersPath = '/reminders';
}
