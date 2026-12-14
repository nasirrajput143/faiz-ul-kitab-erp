import 'app_language.dart';

/// Phase 7E: systematic UI string table, key -> (English, Urdu).
///
/// Urdu is Pakistani Urdu (the vocabulary a madrasa office actually uses:
/// طلباء، اساتذہ، حاضری، فیس، بقایا جات...). Add new keys here first, then
/// use `context.tr('key')` in the page. Every key must have both
/// languages non-empty — enforced by test/phase7e_i18n_hijri_test.dart.
class AppStrings {
  AppStrings._();

  static String lookup(String key, AppLanguage language) {
    final entry = table[key];
    if (entry == null) return key;
    return language == AppLanguage.ur ? entry.ur : entry.en;
  }

  static const Map<String, ({String en, String ur})> table = {
    // ---- App / shell / navigation ----
    'app_name': (en: 'Faiz-ul-Kitab', ur: 'فیض الکتاب'),
    'home': (en: 'Home', ur: 'ہوم'),
    'dashboard': (en: 'Dashboard', ur: 'ڈیش بورڈ'),
    'welcome': (en: 'Welcome', ur: 'خوش آمدید'),
    'assalamu_alaikum': (en: 'Assalamu Alaikum', ur: 'السلام علیکم'),
    'administrator': (en: 'Administrator', ur: 'منتظم'),
    'super_admin': (en: 'Super Admin', ur: 'منتظمِ اعلٰی'),
    'teacher_portal': (en: 'Teacher Portal', ur: 'اساتذہ پورٹل'),
    'student_portal': (en: 'Student Portal', ur: 'طلباء پورٹل'),
    'parent_portal': (en: 'Parent Portal', ur: 'والدین پورٹل'),
    'my_students': (en: 'My Students Directory', ur: 'میرے طلباء'),
    'settings': (en: 'Settings', ur: 'ترتیبات'),
    'settings_profile': (en: 'Settings & Profile', ur: 'ترتیبات و پروفائل'),
    'logout': (en: 'Logout', ur: 'لاگ آؤٹ'),
    'sign_out': (en: 'Sign Out', ur: 'لاگ آؤٹ'),
    'logout_confirm': (
      en: 'Are you sure you want to sign out of Faiz-ul-Kitab ERP?',
      ur: 'کیا آپ واقعی فیض الکتاب سے لاگ آؤٹ کرنا چاہتے ہیں؟'
    ),
    'language': (en: 'Language', ur: 'زبان'),
    'language_subtitle': (
      en: 'App language / ایپ کی زبان',
      ur: 'ایپ کی زبان / App language'
    ),
    'english': (en: 'English', ur: 'انگریزی'),
    'urdu': (en: 'Urdu', ur: 'اردو'),
    'dark_mode': (en: 'Dark Mode', ur: 'ڈارک موڈ'),
    'dark_theme': (en: 'Dark Theme', ur: 'ڈارک تھیم'),
    'light_theme': (en: 'Light Theme', ur: 'لائٹ تھیم'),
    'switch_to_dark': (en: 'Switch to Dark Theme', ur: 'ڈارک تھیم لگائیں'),
    'switch_to_light': (en: 'Switch to Light Theme', ur: 'لائٹ تھیم لگائیں'),
    'enabled': (en: 'Enabled', ur: 'فعال'),
    'disabled': (en: 'Disabled', ur: 'غیر فعال'),

    // ---- Common actions / vocabulary ----
    'search': (en: 'Search', ur: 'تلاش کریں'),
    'add': (en: 'Add', ur: 'شامل کریں'),
    'save': (en: 'Save', ur: 'محفوظ کریں'),
    'cancel': (en: 'Cancel', ur: 'منسوخ کریں'),
    'delete': (en: 'Delete', ur: 'حذف کریں'),
    'edit': (en: 'Edit', ur: 'ترمیم کریں'),
    'view_all': (en: 'View All', ur: 'سب دیکھیں'),
    'view': (en: 'View', ur: 'دیکھیں'),
    'close': (en: 'Close', ur: 'بند کریں'),
    'confirm': (en: 'Confirm', ur: 'تصدیق کریں'),
    'yes': (en: 'Yes', ur: 'جی ہاں'),
    'no': (en: 'No', ur: 'نہیں'),
    'retry': (en: 'Retry', ur: 'دوبارہ کوشش کریں'),
    'refresh': (en: 'Refresh', ur: 'تازہ کریں'),
    'loading': (en: 'Loading...', ur: 'لوڈ ہو رہا ہے...'),
    'today': (en: 'Today', ur: 'آج'),
    'yesterday': (en: 'Yesterday', ur: 'کل'),
    'tomorrow': (en: 'Tomorrow', ur: 'کل'),
    'date': (en: 'Date', ur: 'تاریخ'),
    'name': (en: 'Name', ur: 'نام'),
    'phone': (en: 'Phone', ur: 'فون نمبر'),
    'address': (en: 'Address', ur: 'پتہ'),
    'email': (en: 'Email', ur: 'ای میل'),
    'status': (en: 'Status', ur: 'حالت'),
    'active': (en: 'Active', ur: 'فعال'),
    'inactive': (en: 'Inactive', ur: 'غیر فعال'),
    'total': (en: 'Total', ur: 'کل'),
    'amount': (en: 'Amount', ur: 'رقم'),
    'remarks': (en: 'Remarks', ur: 'ملاحظات'),
    'required_field': (en: 'This field is required', ur: 'یہ خانہ لازمی ہے'),
    'no_data': (en: 'No data yet.', ur: 'ابھی کوئی ریکارڈ نہیں۔'),
    'select': (en: 'Select', ur: 'منتخب کریں'),
    'all': (en: 'All', ur: 'تمام'),
    'filter': (en: 'Filter', ur: 'فلٹر'),
    'print': (en: 'Print', ur: 'پرنٹ کریں'),
    'share': (en: 'Share', ur: 'شیئر کریں'),
    'download': (en: 'Download', ur: 'ڈاؤن لوڈ کریں'),
    'export': (en: 'Export', ur: 'ایکسپورٹ کریں'),
    'import': (en: 'Import', ur: 'امپورٹ کریں'),
    'backup': (en: 'Backup', ur: 'بیک اپ'),
    'audit_log': (en: 'Audit Log', ur: 'آڈٹ لاگ'),

    // ---- Students / teachers / structure ----
    'students': (en: 'Students', ur: 'طلباء'),
    'students_directory': (en: 'Students Directory', ur: 'طلباء ڈائریکٹری'),
    'student': (en: 'Student', ur: 'طالب علم'),
    'add_student': (en: 'Add Student', ur: 'طالب علم شامل کریں'),
    'admission': (en: 'Admission', ur: 'داخلہ'),
    'teachers': (en: 'Teachers', ur: 'اساتذہ'),
    'teachers_staff': (en: 'Teachers & Staff', ur: 'اساتذہ و عملہ'),
    'teacher': (en: 'Teacher', ur: 'استاد'),
    'staff': (en: 'Staff', ur: 'عملہ'),
    'add_teacher': (en: 'Add Teacher', ur: 'استاد شامل کریں'),
    'classes': (en: 'Classes', ur: 'کلاسز'),
    'classes_subjects': (en: 'Classes & Subjects', ur: 'کلاسز و مضامین'),
    'class': (en: 'Class', ur: 'کلاس'),
    'section': (en: 'Section', ur: 'سیکشن'),
    'subjects': (en: 'Subjects', ur: 'مضامین'),
    'subject': (en: 'Subject', ur: 'مضمون'),
    'academic_year': (en: 'Academic Year', ur: 'تعلیمی سال'),
    'promotion': (en: 'Promotion', ur: 'ترقی'),
    'roll_number': (en: 'Roll Number', ur: 'رول نمبر'),
    'guardian': (en: 'Guardian', ur: 'سرپرست'),
    'parent': (en: 'Parent', ur: 'والدین'),
    'certificates': (en: 'Certificates', ur: 'اسناد'),
    'id_card': (en: 'ID Card', ur: 'شناختی کارڈ'),
    'user_accounts': (en: 'User Accounts', ur: 'صارف اکاؤنٹس'),

    // ---- Attendance ----
    'attendance': (en: 'Attendance', ur: 'حاضری'),
    'attendance_management': (
      en: 'Attendance Management',
      ur: 'حاضری کا انتظام'
    ),
    'daily_attendance': (en: 'Daily Attendance', ur: 'روزانہ حاضری'),
    'mark_attendance': (en: 'Mark Attendance', ur: 'حاضری لگائیں'),
    'attendance_history': (en: 'Attendance History', ur: 'حاضری کا ریکارڈ'),
    'my_attendance_history': (
      en: 'My Attendance History',
      ur: 'میری حاضری کا ریکارڈ'
    ),
    'present': (en: 'Present', ur: 'حاضر'),
    'absent': (en: 'Absent', ur: 'غیر حاضر'),
    'leave': (en: 'Leave', ur: 'رخصت'),
    'late': (en: 'Late', ur: 'تاخیر سے آیا'),
    'attendance_analytics': (en: 'Attendance Analytics', ur: 'حاضری کا جائزہ'),
    'student_attendance': (en: 'Student Attendance', ur: 'طلباء کی حاضری'),
    'staff_attendance': (en: 'Staff Attendance', ur: 'عملے کی حاضری'),
    'todays_attendance': (en: "Today's Attendance", ur: 'آج کی حاضری'),
    'calendar': (en: 'Calendar', ur: 'کیلنڈر'),
    'leave_applications': (en: 'Leave Applications', ur: 'رخصت کی درخواستیں'),
    'apply_leave': (en: 'Apply for Leave', ur: 'رخصت کی درخواست دیں'),

    // ---- Fees / finance ----
    'fees': (en: 'Fees', ur: 'فیس'),
    'fee': (en: 'Fee', ur: 'فیس'),
    'fee_vouchers': (en: 'Fee Vouchers', ur: 'فیس واؤچرز'),
    'fee_structures': (en: 'Fee Structures', ur: 'فیس اسٹرکچر'),
    'collect_fee': (en: 'Collect Fee', ur: 'فیس وصول کریں'),
    'fee_collected': (en: 'Fee Collected', ur: 'وصول شدہ فیس'),
    'fee_pending': (en: 'Fee Pending', ur: 'بقایا فیس'),
    'dues': (en: 'Dues', ur: 'بقایا جات'),
    'dues_defaulters': (en: 'Dues & Defaulters', ur: 'بقایا جات و نادہندگان'),
    'outstanding_dues': (en: 'Outstanding Dues', ur: 'بقایا واجبات'),
    'finance': (en: 'Finance', ur: 'مالیات'),
    'finance_accounts': (en: 'Finance & Accounts', ur: 'مالیات و کھاتے'),
    'finance_ledger': (en: 'Finance & Ledger', ur: 'مالیات و کھاتہ'),
    'finance_overview': (en: 'Finance Overview', ur: 'مالی جائزہ'),
    'ledger': (en: 'Ledger', ur: 'کھاتہ'),
    'payroll': (en: 'Payroll', ur: 'تنخواہیں'),
    'salary': (en: 'Salary', ur: 'تنخواہ'),
    'donations': (en: 'Donations', ur: 'عطیات'),
    'zakat': (en: 'Zakat', ur: 'زکوٰۃ'),
    'expenses': (en: 'Expenses', ur: 'اخراجات'),
    'income': (en: 'Income', ur: 'آمدنی'),
    'receipt': (en: 'Receipt', ur: 'رسید'),
    'monthly_collection': (en: 'Monthly Collection', ur: 'ماہانہ وصولی'),
    'collected_this_month': (en: 'Collected This Month', ur: 'اس ماہ کی وصولی'),
    'paid': (en: 'Paid', ur: 'ادا شدہ'),
    'unpaid': (en: 'Unpaid', ur: 'غیر ادا شدہ'),
    'partial': (en: 'Partial', ur: 'جزوی ادا شدہ'),
    'concession': (en: 'Concession', ur: 'رعایت'),
    'late_fine': (en: 'Late Fine', ur: 'تاخیر کا جرمانہ'),
    'payment_history': (en: 'Payment History', ur: 'ادائیگی کا ریکارڈ'),

    // ---- Academics: exams, hifz, diary, timetable, notices ----
    'exams': (en: 'Exams', ur: 'امتحانات'),
    'exams_grading': (en: 'Exams & Grading', ur: 'امتحانات و گریڈنگ'),
    'results': (en: 'Results', ur: 'نتائج'),
    'exam_results': (en: 'Exam Results', ur: 'امتحانی نتائج'),
    'report_card': (en: 'Report Card', ur: 'رپورٹ کارڈ'),
    'marks': (en: 'Marks', ur: 'نمبر'),
    'grade': (en: 'Grade', ur: 'گریڈ'),
    'hifz': (en: 'Hifz', ur: 'حفظ'),
    'hifz_progress': (en: 'Hifz Progress', ur: 'حفظ کی پیش رفت'),
    'hifz_tracker': (en: 'Hifz Progress Tracker', ur: 'حفظ و ناظرہ'),
    'hifz_department': (en: 'Hifz Department', ur: 'شعبہ حفظ'),
    'children_hifz': (en: 'Children Hifz Progress', ur: 'بچوں کی حفظ پیش رفت'),
    'diary': (en: 'Diary', ur: 'ڈائری'),
    'homework': (en: 'Homework', ur: 'گھر کا کام'),
    'timetable': (en: 'Timetable', ur: 'نظام الاوقات'),
    'notices': (en: 'Notices', ur: 'اعلانات'),
    'notices_circulars': (en: 'Notices & Circulars', ur: 'اعلانات و مراسلے'),
    'notice_board': (en: 'Notice Board', ur: 'نوٹس بورڈ'),
    'no_notices': (en: 'No notices yet.', ur: 'ابھی کوئی اعلان نہیں۔'),
    'reports': (en: 'Reports', ur: 'رپورٹس'),
    'reports_center': (en: 'Reports Center', ur: 'رپورٹس سینٹر'),
    'reports_analytics': (
      en: 'Reports & Analytics Hub',
      ur: 'رپورٹس و اعدادوشمار'
    ),
    'reports_export': (en: 'Reports & Export', ur: 'رپورٹس و ایکسپورٹ'),

    // ---- Dashboard ----
    'dashboard_title': (
      en: 'Faiz-ul-Kitab Executive ERP',
      ur: 'فیض الکتاب انتظامی نظام'
    ),
    'dashboard_hero_title': (
      en: 'Assalamu Alaikum, Administrator',
      ur: 'السلام علیکم، منتظم صاحب'
    ),
    'dashboard_hero_subtitle': (
      en: 'Faiz-ul-Kitab Educational Complex • Executive Hub',
      ur: 'فیض الکتاب تعلیمی کمپلیکس • انتظامی مرکز'
    ),
    'quick_actions': (
      en: 'Institutional Quick Actions',
      ur: 'فوری انتظامی سہولیات'
    ),
    'metrics_overview': (
      en: 'Executive Metrics Overview',
      ur: 'ادارتی اعدادوشمار'
    ),
    'total_students': (en: 'Total Students', ur: 'کل طلباء'),
    'total_teachers': (en: 'Total Teachers', ur: 'کل اساتذہ'),
    'teachers_staff_short': (en: 'Teachers / Staff', ur: 'اساتذہ و عملہ'),
    'students_list': (en: 'Students List', ur: 'طلباء کی فہرست'),
    'faculty_staff': (en: 'Faculty / Staff', ur: 'اساتذہ و عملہ'),
    'hifz_dept_progress': (en: 'Hifz Dept Progress', ur: 'شعبہ حفظ کی پیش رفت'),
    'enrolled': (en: 'Enrolled', ur: 'داخل شدہ'),
    'enrolled_students': (en: 'Enrolled Students', ur: 'داخل شدہ طلباء'),
    'huffaz_this_month': (en: 'Huffaz This Month', ur: 'اس ماہ کے حفاظ'),
    'recent_activity': (en: 'Recent System Log', ur: 'حالیہ سرگرمیاں'),
    'no_recent_activity': (
      en: 'No recent activity yet.',
      ur: 'ابھی کوئی حالیہ سرگرمی نہیں۔'
    ),
    'hijri_date': (en: 'Hijri Date', ur: 'ہجری تاریخ'),

    // ---- Settings page ----
    'settings_title': (
      en: 'Settings & Institution Profile',
      ur: 'ترتیبات و ادارے کا پروفائل'
    ),
    'settings_hero_title': (
      en: 'System Preferences & Campus Profile',
      ur: 'نظام کی ترتیبات و ادارے کا پروفائل'
    ),
    'settings_hero_subtitle': (
      en: 'Madrasa Information, Configurations & Security',
      ur: 'مدرسے کی معلومات، ترتیبات و سیکیورٹی'
    ),
    'administrative_sections': (
      en: 'Administrative Sections',
      ur: 'انتظامی شعبہ جات'
    ),
    'institution_info': (en: 'Institution Info', ur: 'مدرسے کی معلومات'),
    'institution_info_note': (
      en: 'This information is used in reports and receipts once saved.',
      ur: 'یہ معلومات محفوظ کرنے پر رپورٹس اور رسیدوں میں استعمال ہوں گی۔'
    ),
    'institution_name': (en: 'Institution Name', ur: 'ادارے کا نام'),
    'campus_address': (en: 'Campus Address', ur: 'ادارے کا پتہ'),
    'contact_phone': (en: 'Contact Phone', ur: 'رابطہ فون نمبر'),
    'system_preferences': (en: 'System Preferences', ur: 'نظام کی ترتیبات'),
    'security': (en: 'Security', ur: 'سیکیورٹی'),
    'change_my_password': (en: 'Change My Password', ur: 'اپنا پاس ورڈ بدلیں'),
    'change_password_subtitle': (
      en: 'Set a new password after verifying the current one',
      ur: 'موجودہ پاس ورڈ کی تصدیق کے بعد نیا پاس ورڈ مقرر کریں'
    ),
    'save_preferences': (en: 'Save Preferences', ur: 'ترتیبات محفوظ کریں'),
    'system_settings': (en: 'System Settings', ur: 'نظام کی ترتیبات'),
  };
}
