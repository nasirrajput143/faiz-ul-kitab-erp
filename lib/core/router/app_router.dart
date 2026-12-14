import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/features/app/presentation/pages/app_shell.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/pages/attendance_summary_page.dart';
import 'package:faiz_ul_kitab/features/attendance_management/presentation/pages/mark_attendance_page.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/pages/login_page.dart';
import 'package:faiz_ul_kitab/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/fee_collection_page.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/fee_voucher_list_page.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/finance_overview_page.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/pages/hifz_progress_list_page.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/pages/hifz_record_page.dart';
import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/pages/report_detail_page.dart';
import 'package:faiz_ul_kitab/features/reports_management/presentation/pages/reports_overview_page.dart';
import 'package:faiz_ul_kitab/features/settings_management/presentation/pages/settings_page.dart';
import 'package:faiz_ul_kitab/features/account_management/presentation/pages/account_management_page.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/pages/student_admission_page.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/pages/student_list_page.dart';
import 'package:faiz_ul_kitab/features/student_management/presentation/pages/student_profile_page.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/student_portal/presentation/pages/student_dashboard_page.dart';
import 'package:faiz_ul_kitab/features/parent_portal/presentation/pages/parent_dashboard_page.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/pages/teacher_list_page.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/pages/teacher_onboarding_page.dart';
import 'package:faiz_ul_kitab/features/teacher_management/presentation/pages/teacher_profile_page.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';
import 'package:faiz_ul_kitab/features/teacher_portal/presentation/pages/teacher_dashboard_page.dart';
import 'package:faiz_ul_kitab/features/teacher_portal/presentation/pages/teacher_roster_page.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/expense_ledger_page.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/fee_structures_page.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/concessions_page.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/dues_ageing_page.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/payment_history_page.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/pages/donations_page.dart';
import 'package:faiz_ul_kitab/features/payroll_management/presentation/pages/payroll_page.dart';
import 'package:faiz_ul_kitab/features/payroll_management/presentation/pages/salary_profiles_page.dart';

import 'package:faiz_ul_kitab/features/academic_results/presentation/pages/academic_results_page.dart';
import 'package:faiz_ul_kitab/features/academic_results/presentation/pages/result_entry_page.dart';
import 'package:faiz_ul_kitab/features/academic_results/presentation/pages/academic_performance_page.dart';
import 'package:faiz_ul_kitab/features/academic_diary/presentation/pages/student_diary_page.dart';
import 'package:faiz_ul_kitab/features/academic_diary/presentation/pages/teacher_diary_entry_page.dart';
import 'package:faiz_ul_kitab/features/timetable/presentation/pages/timetable_schedule_page.dart';
import 'package:faiz_ul_kitab/features/timetable/presentation/pages/timetable_management_page.dart';
import 'package:faiz_ul_kitab/features/notices/presentation/pages/notices_list_page.dart';
import 'package:faiz_ul_kitab/features/structure_management/presentation/pages/structure_management_page.dart';
import 'package:faiz_ul_kitab/features/notices/presentation/pages/notice_creation_page.dart';
import 'package:faiz_ul_kitab/features/exams/presentation/pages/exams_page.dart';
import 'package:faiz_ul_kitab/features/hifz_management/presentation/pages/hifz_student_progress_page.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/presentation/pages/calendar_page.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/presentation/pages/leave_applications_page.dart';
import 'package:faiz_ul_kitab/features/data_tools/presentation/pages/import_page.dart';
import 'package:faiz_ul_kitab/features/data_tools/presentation/pages/backup_page.dart';
import 'package:faiz_ul_kitab/features/audit_log/presentation/pages/audit_log_page.dart';
import 'package:faiz_ul_kitab/features/admissions/presentation/pages/admissions_page.dart';
import 'package:faiz_ul_kitab/features/library/presentation/pages/library_page.dart';
import 'package:faiz_ul_kitab/features/reminders/presentation/pages/reminder_center_page.dart';

class AppRouter {
  static String _defaultLocationForRole(UserRole role) {
    switch (role) {
      case UserRole.teacher:
        return RouteNames.teacherPortalPath;
      case UserRole.student:
        return RouteNames.studentPortalPath;
      case UserRole.parent:
        return RouteNames.parentPortalPath;
      case UserRole.admin:
      case UserRole.principal:
      case UserRole.accountant:
        return RouteNames.dashboardPath;
    }
  }

  static bool _isPathAllowedForRole(UserRole role, String location) {
    // User account management is admin-only, even though principal and
    // accountant otherwise have full access below.
    if (location == RouteNames.userAccountsPath) {
      return role == UserRole.admin;
    }

    // Phase 7 restricted tools (checked before the broad admin access).
    if (location == RouteNames.backupExportPath) {
      return role == UserRole.admin;
    }
    if (location == RouteNames.dataImportPath ||
        location == RouteNames.auditLogPath) {
      return role == UserRole.admin || role == UserRole.principal;
    }
    // Phase 8 admissions pipeline: admin/principal only.
    if (location == RouteNames.admissionsPath) {
      return role == UserRole.admin || role == UserRole.principal;
    }
    // Phase 8E Reminder Center: admin/principal only.
    if (location == RouteNames.remindersPath) {
      return role == UserRole.admin || role == UserRole.principal;
    }
    if (location == RouteNames.leaveApplicationsPath) {
      return role != UserRole.accountant;
    }
    if (location == RouteNames.calendarPath) {
      return true; // Audience filtering happens in page + RLS.
    }
    if (location == RouteNames.libraryPath) {
      return true; // Manage actions + own-loan scoping in page + RLS.
    }

    if (role == UserRole.admin ||
        role == UserRole.principal ||
        role == UserRole.accountant) {
      return true; // Full access for administrative roles
    }

    if (location == RouteNames.settingsPath ||
        location == RouteNames.noticesPath) {
      return true; // All roles can access settings and authorized notices
    }

    if (role == UserRole.teacher) {
      return location.startsWith('/teacher') ||
          location.startsWith('/attendance') ||
          location.startsWith('/hifz') ||
          location.startsWith('/students') ||
          location.startsWith('/academics') ||
          location == RouteNames.noticesPath;
    }

    if (role == UserRole.student) {
      return location.startsWith('/student') ||
          location == RouteNames.hifzProgressPath ||
          location == RouteNames.hifzStudentProgressPath ||
          location == RouteNames.attendanceSummaryPath ||
          location == RouteNames.academicResultsPath ||
          location == RouteNames.academicPerformancePath ||
          location == RouteNames.studentDiaryPath ||
          location == RouteNames.timetableSchedulePath ||
          location == RouteNames.noticesPath;
    }

    if (role == UserRole.parent) {
      return location.startsWith('/parent') ||
          location == RouteNames.hifzProgressPath ||
          location == RouteNames.hifzStudentProgressPath ||
          location == RouteNames.attendanceSummaryPath ||
          location == RouteNames.feeVouchersPath ||
          location == RouteNames.academicResultsPath ||
          location == RouteNames.academicPerformancePath ||
          location == RouteNames.studentDiaryPath ||
          location == RouteNames.timetableSchedulePath ||
          location == RouteNames.noticesPath;
    }

    return false;
  }

  static GoRouter createRouter(AuthBloc authBloc, {String? initialLocation}) {
    return GoRouter(
      initialLocation: initialLocation ?? RouteNames.dashboardPath,
      refreshListenable: GoRouterRefreshStream(authBloc.stream),
      redirect: (BuildContext context, GoRouterState state) {
        final authState = authBloc.state;
        final isLoggingIn = state.matchedLocation == RouteNames.loginPath;

        if (authState is UnauthenticatedState || authState is AuthErrorState) {
          return isLoggingIn ? null : RouteNames.loginPath;
        }

        if (authState is AuthenticatedState) {
          final role = authState.user.role;
          final defaultLocation = _defaultLocationForRole(role);

          if (isLoggingIn) {
            return defaultLocation;
          }

          if (state.matchedLocation == RouteNames.userAccountsPath &&
              role != UserRole.admin) {
            return defaultLocation;
          }

          if (!_isPathAllowedForRole(role, state.matchedLocation)) {
            return defaultLocation;
          }
        }

        return null;
      },
      routes: [
        GoRoute(
          path: RouteNames.loginPath,
          name: RouteNames.login,
          builder: (context, state) => const LoginPage(),
        ),
        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            // '/' is not a screen of its own; /dashboard is canonical.
            GoRoute(
              path: '/',
              redirect: (context, state) => RouteNames.dashboardPath,
            ),
            GoRoute(
              path: RouteNames.dashboardPath,
              name: RouteNames.dashboard,
              builder: (context, state) => const DashboardPage(),
            ),
            GoRoute(
              path: RouteNames.teacherPortalPath,
              name: RouteNames.teacherPortal,
              builder: (context, state) => const TeacherDashboardPage(),
            ),
            GoRoute(
              path: RouteNames.teacherRosterPath,
              name: RouteNames.teacherRoster,
              builder: (context, state) => const TeacherRosterPage(),
            ),
            GoRoute(
              path: RouteNames.studentPortalPath,
              name: RouteNames.studentPortal,
              builder: (context, state) => const StudentDashboardPage(),
            ),
            GoRoute(
              path: RouteNames.parentPortalPath,
              name: RouteNames.parentPortal,
              builder: (context, state) => const ParentDashboardPage(),
            ),
            GoRoute(
              path: RouteNames.studentsListPath,
              name: RouteNames.studentsList,
              builder: (context, state) {
                final dept = state.uri.queryParameters['department'];
                final status = state.uri.queryParameters['status'];
                return StudentListPage(
                    initialDepartment: dept, initialStatus: status);
              },
            ),
            GoRoute(
              path: RouteNames.studentAdmissionPath,
              name: RouteNames.studentAdmission,
              builder: (context, state) => const StudentAdmissionPage(),
            ),
            GoRoute(
              path: RouteNames.studentProfilePath,
              name: RouteNames.studentProfile,
              builder: (context, state) {
                final studentId = state.pathParameters['id'] ?? '';
                final student = state.extra as StudentModel?;
                return StudentProfilePage(
                  studentId: studentId,
                  initialStudent: student,
                );
              },
            ),
            GoRoute(
              path: RouteNames.financeOverviewPath,
              name: RouteNames.financeOverview,
              builder: (context, state) => const FinanceOverviewPage(),
            ),
            GoRoute(
              path: RouteNames.collectFeePath,
              name: RouteNames.collectFee,
              builder: (context, state) => const FeeCollectionPage(),
            ),
            GoRoute(
              path: RouteNames.feeVouchersPath,
              name: RouteNames.feeVouchers,
              builder: (context, state) => const FeeVoucherListPage(),
            ),
            GoRoute(
              path: RouteNames.expenseLedgerPath,
              name: RouteNames.expenseLedger,
              builder: (context, state) => const ExpenseLedgerPage(),
            ),
            GoRoute(
              path: RouteNames.feeStructuresPath,
              name: RouteNames.feeStructures,
              builder: (context, state) => const FeeStructuresPage(),
            ),
            GoRoute(
              path: RouteNames.concessionsPath,
              name: RouteNames.concessions,
              builder: (context, state) => const ConcessionsPage(),
            ),
            GoRoute(
              path: RouteNames.duesAgeingPath,
              name: RouteNames.duesAgeing,
              builder: (context, state) => const DuesAgeingPage(),
            ),
            GoRoute(
              path: RouteNames.paymentHistoryPath,
              name: RouteNames.paymentHistory,
              builder: (context, state) => const PaymentHistoryPage(),
            ),
            GoRoute(
              path: RouteNames.donationsPath,
              name: RouteNames.donations,
              builder: (context, state) => const DonationsPage(),
            ),
            GoRoute(
              path: RouteNames.payrollPath,
              name: RouteNames.payroll,
              builder: (context, state) => const PayrollPage(),
            ),
            GoRoute(
              path: RouteNames.salaryProfilesPath,
              name: RouteNames.salaryProfiles,
              builder: (context, state) => const SalaryProfilesPage(),
            ),
            GoRoute(
              path: RouteNames.markAttendancePath,
              name: RouteNames.markAttendance,
              builder: (context, state) {
                final filter = state.uri.queryParameters['filter'];
                return MarkAttendancePage(initialFilter: filter);
              },
            ),
            GoRoute(
              path: RouteNames.attendanceSummaryPath,
              name: RouteNames.attendanceSummary,
              builder: (context, state) => const AttendanceSummaryPage(),
            ),
            GoRoute(
              path: RouteNames.hifzRecordPath,
              name: RouteNames.hifzRecord,
              builder: (context, state) => const HifzRecordPage(),
            ),
            GoRoute(
              path: RouteNames.hifzProgressPath,
              name: RouteNames.hifzProgress,
              builder: (context, state) {
                final section = state.uri.queryParameters['section'];
                return HifzProgressListPage(initialSection: section);
              },
            ),
            GoRoute(
              path: RouteNames.teachersListPath,
              name: RouteNames.teachersList,
              builder: (context, state) {
                final category = state.uri.queryParameters['category'];
                return TeacherListPage(initialCategory: category);
              },
            ),
            GoRoute(
              path: RouteNames.teacherOnboardingPath,
              name: RouteNames.teacherOnboarding,
              builder: (context, state) => const TeacherOnboardingPage(),
            ),
            GoRoute(
              path: RouteNames.teacherProfilePath,
              name: RouteNames.teacherProfile,
              builder: (context, state) {
                final teacherId = state.pathParameters['id'] ?? '';
                final teacher = state.extra as Teacher?;
                return TeacherProfilePage(
                  teacherId: teacherId,
                  initialTeacher: teacher,
                );
              },
            ),
            GoRoute(
              path: RouteNames.reportsOverviewPath,
              name: RouteNames.reportsOverview,
              builder: (context, state) => const ReportsOverviewPage(),
            ),
            GoRoute(
              path: RouteNames.reportDetailPath,
              name: RouteNames.reportDetail,
              builder: (context, state) {
                final report = state.extra as ReportItem?;
                if (report == null) {
                  return const ReportsOverviewPage();
                }
                return ReportDetailPage(report: report);
              },
            ),
            GoRoute(
              path: RouteNames.settingsPath,
              name: RouteNames.settings,
              builder: (context, state) => const SettingsPage(),
            ),
            GoRoute(
              path: RouteNames.userAccountsPath,
              name: RouteNames.userAccounts,
              builder: (context, state) => const AccountManagementPage(),
            ),
            GoRoute(
              path: RouteNames.academicResultsPath,
              name: RouteNames.academicResults,
              builder: (context, state) {
                // Staff/parents may pass the explicitly selected student;
                // without one the page resolves the signed-in student.
                final student = state.extra is StudentModel
                    ? state.extra as StudentModel
                    : null;
                return AcademicResultsPage(
                  studentRollNumber: student?.rollNumber,
                  studentName: student?.fullName,
                );
              },
            ),
            GoRoute(
              path: RouteNames.resultEntryPath,
              name: RouteNames.resultEntry,
              builder: (context, state) => const ResultEntryPage(),
            ),
            GoRoute(
              path: RouteNames.academicPerformancePath,
              name: RouteNames.academicPerformance,
              builder: (context, state) {
                final studentId = state.uri.queryParameters['studentId'];
                final extraStudent = state.extra is StudentModel
                    ? state.extra as StudentModel
                    : null;
                return AcademicPerformancePage(
                  studentId: studentId,
                  initialStudent: extraStudent,
                );
              },
            ),
            GoRoute(
              path: RouteNames.studentDiaryPath,
              name: RouteNames.studentDiary,
              builder: (context, state) {
                final student = state.extra is StudentModel
                    ? state.extra as StudentModel
                    : null;
                return StudentDiaryPage(
                  studentRollNumberOverride: student?.rollNumber,
                  studentNameOverride: student?.fullName,
                );
              },
            ),
            GoRoute(
              path: RouteNames.teacherDiaryManagePath,
              name: RouteNames.teacherDiaryManage,
              builder: (context, state) => const TeacherDiaryEntryPage(),
            ),
            GoRoute(
              path: RouteNames.timetableSchedulePath,
              name: RouteNames.timetableSchedule,
              builder: (context, state) => const TimetableSchedulePage(),
            ),
            GoRoute(
              path: RouteNames.timetableManagementPath,
              name: RouteNames.timetableManagement,
              builder: (context, state) => const TimetableManagementPage(),
            ),
            GoRoute(
              path: RouteNames.structureManagementPath,
              name: RouteNames.structureManagement,
              builder: (context, state) => const StructureManagementPage(),
            ),
            GoRoute(
              path: RouteNames.examsPath,
              name: RouteNames.exams,
              builder: (context, state) => const ExamsPage(),
            ),
            GoRoute(
              path: RouteNames.hifzStudentProgressPath,
              name: RouteNames.hifzStudentProgress,
              builder: (context, state) => HifzStudentProgressPage(
                studentId: state.uri.queryParameters['studentId'] ?? '',
                rollNumber: state.uri.queryParameters['roll'] ?? '',
                studentName: state.uri.queryParameters['name'] ?? '',
              ),
            ),
            GoRoute(
              path: RouteNames.noticesPath,
              name: RouteNames.notices,
              builder: (context, state) => const NoticesListPage(),
            ),
            GoRoute(
              path: RouteNames.noticeManagePath,
              name: RouteNames.noticeManage,
              builder: (context, state) => const NoticeCreationPage(),
            ),
            GoRoute(
              path: RouteNames.calendarPath,
              name: RouteNames.calendar,
              builder: (context, state) => const CalendarPage(),
            ),
            GoRoute(
              path: RouteNames.leaveApplicationsPath,
              name: RouteNames.leaveApplications,
              builder: (context, state) => const LeaveApplicationsPage(),
            ),
            GoRoute(
              path: RouteNames.dataImportPath,
              name: RouteNames.dataImport,
              builder: (context, state) => const DataImportPage(),
            ),
            GoRoute(
              path: RouteNames.backupExportPath,
              name: RouteNames.backupExport,
              builder: (context, state) => const BackupExportPage(),
            ),
            GoRoute(
              path: RouteNames.auditLogPath,
              name: RouteNames.auditLog,
              builder: (context, state) => const AuditLogPage(),
            ),
            GoRoute(
              path: RouteNames.admissionsPath,
              name: RouteNames.admissions,
              builder: (context, state) => const AdmissionsPage(),
            ),
            GoRoute(
              path: RouteNames.libraryPath,
              name: RouteNames.library,
              builder: (context, state) => const LibraryPage(),
            ),
            GoRoute(
              path: RouteNames.remindersPath,
              name: RouteNames.reminders,
              builder: (context, state) => const ReminderCenterPage(),
            ),
          ],
        ),
      ],
    );
  }
}

class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    stream.listen((_) => notifyListeners());
  }
}
