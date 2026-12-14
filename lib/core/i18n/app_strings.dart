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
    'academics_section': (en: 'Academics', ur: 'تعلیمی امور'),
    'finance_section': (en: 'Finance', ur: 'مالی امور'),
    'operations_section': (en: 'Operations', ur: 'انتظامی امور'),
    'classes_promotion': (en: 'Classes & Promotion', ur: 'کلاسز و ترقی'),
    'donations_zakat': (en: 'Donations & Zakat', ur: 'عطیات و زکوٰۃ'),
    'id_cards_certificates': (
      en: 'ID Cards & Certificates',
      ur: 'شناختی کارڈ و اسناد'
    ),
    'id_cards': (en: 'ID Cards', ur: 'شناختی کارڈز'),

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

    // ---- Phase 8: Library ----
    'library': (en: 'Library', ur: 'لائبریری'),
    'library_catalog': (en: 'Catalog', ur: 'کیٹلاگ'),
    'library_book': (en: 'Book', ur: 'کتاب'),
    'library_add_book': (en: 'Add Book', ur: 'کتاب شامل کریں'),
    'library_book_title': (en: 'Book Title', ur: 'کتاب کا عنوان'),
    'library_author': (en: 'Author', ur: 'مصنف'),
    'library_category': (en: 'Category', ur: 'زمرہ'),
    'library_shelf': (en: 'Shelf', ur: 'الماری / شیلف'),
    'library_total_copies': (en: 'Total Copies', ur: 'کل کاپیاں'),
    'library_available': (en: 'available', ur: 'دستیاب'),
    'library_not_available': (en: 'Not available', ur: 'دستیاب نہیں'),
    'library_search_hint': (
      en: 'Search title, author, category, ISBN...',
      ur: 'عنوان، مصنف، زمرہ یا ISBN تلاش کریں...'
    ),
    'library_issue': (en: 'Issue', ur: 'جاری کریں'),
    'library_issue_book': (en: 'Issue Book', ur: 'کتاب جاری کریں'),
    'library_issued': (en: 'Issued', ur: 'جاری شدہ'),
    'library_my_books': (en: 'My Books', ur: 'میری کتابیں'),
    'library_overdue': (en: 'Overdue', ur: 'تاخیر شدہ'),
    'library_history': (en: 'History', ur: 'ریکارڈ'),
    'library_due': (en: 'Due', ur: 'واپسی'),
    'library_due_date': (en: 'Due Date', ur: 'واپسی کی تاریخ'),
    'library_days_late': (en: 'days late', ur: 'دن تاخیر'),
    'library_return': (en: 'Return', ur: 'واپس'),
    'library_returned': (en: 'Returned', ur: 'واپس ہو گئی'),
    'library_fine': (en: 'Fine', ur: 'جرمانہ'),
    'library_fine_unpaid': (en: 'unpaid', ur: 'بقایا'),
    'library_mark_fine_paid': (
      en: 'Mark fine paid',
      ur: 'جرمانہ وصول درج کریں'
    ),

    // ---- Phase 8A: parent/student portal home ----
    'select_child': (en: 'Select Child', ur: 'بچہ منتخب کریں'),
    'fee_dues': (en: 'Fee Dues', ur: 'فیس بقایا جات'),
    'no_dues': (en: 'No dues', ur: 'کوئی بقایا نہیں'),
    'due': (en: 'Due', ur: 'واجب الادا'),
    'overdue': (en: 'Overdue', ur: 'تاخیر شدہ'),
    'latest_result': (en: 'Latest Result', ur: 'تازہ نتیجہ'),
    'no_published_result': (
      en: 'No published result yet',
      ur: 'ابھی کوئی شائع شدہ نتیجہ نہیں'
    ),
    'legacy_result': (en: 'Overall result', ur: 'مجموعی نتیجہ'),
    'no_records': (en: 'No records', ur: 'ریکارڈ نہیں'),
    'last_90_days': (en: 'last 90 days', ur: 'گزشتہ 90 دن'),
    'para': (en: 'Para', ur: 'پارہ'),
    'completed': (en: 'completed', ur: 'مکمل'),
    'diary_homework': (en: 'Diary & Homework', ur: 'روزنامچہ و گھر کا کام'),
    'classwork': (en: 'Classwork', ur: 'کلاس کا کام'),
    'no_homework': (
      en: 'No homework assigned yet.',
      ur: 'ابھی کوئی گھر کا کام نہیں دیا گیا۔'
    ),
    'todays_timetable': (en: "Today's Timetable", ur: 'آج کا نظام الاوقات'),
    'no_classes_today': (
      en: 'No classes scheduled for today.',
      ur: 'آج کوئی کلاس مقرر نہیں۔'
    ),
    'upcoming_events': (en: 'Upcoming Events', ur: 'آئندہ تقریبات'),
    'no_upcoming_events': (
      en: 'No upcoming events or holidays.',
      ur: 'کوئی آئندہ تقریب یا چھٹی نہیں۔'
    ),
    'holiday': (en: 'Holiday', ur: 'چھٹی'),
    'leave_status': (en: 'Leave Status', ur: 'رخصت کی حالت'),
    'no_leave_applications': (
      en: 'No leave applications yet.',
      ur: 'ابھی کوئی رخصت کی درخواست نہیں۔'
    ),
    'fee_payment_history': (
      en: 'Fee & Payment History',
      ur: 'فیس و ادائیگی کا ریکارڈ'
    ),
    'no_fee_vouchers': (
      en: 'No fee vouchers yet.',
      ur: 'ابھی کوئی فیس واؤچر نہیں۔'
    ),
    'reversed': (en: 'reversed', ur: 'واپس شدہ'),

    // ---- Phase 8E: Reminder Center ----
    'reminder_center': (en: 'Reminder Center', ur: 'یاددہانی مرکز'),
    'reminders': (en: 'Reminders', ur: 'یاددہانیاں'),
    'todays_absentees': (en: "Today's Absentees", ur: 'آج کے غیر حاضر طلباء'),
    'fee_defaulters': (en: 'Fee Defaulters', ur: 'فیس نادہندگان'),
    'pending_leave': (
      en: 'Pending Leave Applications',
      ur: 'زیرِ غور رخصت درخواستیں'
    ),
    'library_overdue_books': (
      en: 'Library Books Overdue',
      ur: 'لائبریری کی تاخیر شدہ کتابیں'
    ),
    'queue_push': (en: 'Queue Push', ur: 'پش قطار میں ڈالیں'),
    'push_queued': (en: 'Push queued', ur: 'پش قطار میں شامل ہو گئی'),
    'whatsapp_reminder': (en: 'WhatsApp Reminder', ur: 'واٹس ایپ یاددہانی'),
    'no_reminders': (
      en: 'Nothing needs a reminder right now. Alhamdulillah!',
      ur: 'اس وقت کسی یاددہانی کی ضرورت نہیں۔ الحمد للہ!'
    ),
    'guardian_phone_missing': (
      en: 'Guardian mobile number is missing or invalid.',
      ur: 'سرپرست کا درست موبائل نمبر موجود نہیں ہے۔'
    ),
    'whatsapp_open_failed': (
      en: 'WhatsApp could not be opened.',
      ur: 'واٹس ایپ نہیں کھل سکا۔'
    ),
    // ---- Phase 8 B+C: documents + admissions ----
    'documents': (en: 'Documents / دستاویزات', ur: 'دستاویزات / Documents'),
    'document_checklist': (
      en: 'Required Documents / ضروری دستاویزات',
      ur: 'ضروری دستاویزات / Required Documents'
    ),
    'document_present': (en: 'Present / موجود', ur: 'موجود / Present'),
    'document_missing': (en: 'Missing / باقی', ur: 'باقی / Missing'),
    'upload_document': (
      en: 'Upload Document / دستاویز شامل کریں',
      ur: 'دستاویز شامل کریں / Upload Document'
    ),
    'document_type': (en: 'Document Type / قسم', ur: 'دستاویز کی قسم / Type'),
    'document_title_optional': (
      en: 'Title (optional) / عنوان (اختیاری)',
      ur: 'عنوان (اختیاری) / Title (optional)'
    ),
    'no_documents': (
      en: 'No documents uploaded yet. / ابھی کوئی دستاویز نہیں۔',
      ur: 'ابھی کوئی دستاویز اپ لوڈ نہیں ہوئی۔'
    ),
    'choose_file': (
      en: 'Choose File (PDF/Image)',
      ur: 'فائل منتخب کریں (PDF/تصویر)'
    ),
    'gallery': (en: 'Gallery / گیلری', ur: 'گیلری / Gallery'),
    'camera': (en: 'Camera / کیمرہ', ur: 'کیمرہ / Camera'),
    'admissions': (en: 'Admissions / داخلے', ur: 'داخلے / Admissions'),
    'admission_applications': (
      en: 'Admission Applications / داخلہ درخواستیں',
      ur: 'داخلہ درخواستیں / Admission Applications'
    ),
    'new_application': (
      en: 'New Application / نئی درخواست',
      ur: 'نئی درخواست / New Application'
    ),
    'edit_application': (
      en: 'Edit Application / درخواست میں ترمیم',
      ur: 'درخواست میں ترمیم / Edit Application'
    ),
    'applicant_name': (
      en: 'Applicant Name / امیدوار کا نام',
      ur: 'امیدوار کا نام'
    ),
    'father_name': (en: 'Father Name / والد کا نام', ur: 'والد کا نام'),
    'guardian_phone': (
      en: 'Guardian Phone / سرپرست کا فون',
      ur: 'سرپرست کا فون نمبر'
    ),
    'desired_class': (en: 'Desired Class / مطلوبہ کلاس', ur: 'مطلوبہ کلاس'),
    'desired_class_text': (
      en: 'Class (free text) / کلاس (تحریری)',
      ur: 'کلاس (تحریری) / Class (free text)'
    ),
    'date_of_birth': (en: 'Date of Birth / تاریخ پیدائش', ur: 'تاریخ پیدائش'),
    'previous_school': (
      en: 'Previous School / پچھلا مدرسہ/اسکول',
      ur: 'پچھلا مدرسہ/اسکول'
    ),
    'move_to_stage': (en: 'Move to Stage / مرحلہ بدلیں', ur: 'مرحلہ بدلیں'),
    'waitlist': (en: 'Waitlist / انتظار فہرست', ur: 'انتظار فہرست'),
    'waitlist_up': (
      en: 'Move up in waitlist',
      ur: 'انتظار فہرست میں اوپر کریں'
    ),
    'waitlist_down': (
      en: 'Move down in waitlist',
      ur: 'انتظار فہرست میں نیچے کریں'
    ),
    'convert_to_student': (
      en: 'Convert to Student / طالب علم بنائیں',
      ur: 'طالب علم بنائیں / Convert to Student'
    ),
    'converted': (en: 'Converted / طالب علم بن گیا', ur: 'طالب علم بن گیا'),
    'view_student': (
      en: 'View Student / طالب علم دیکھیں',
      ur: 'طالب علم دیکھیں'
    ),
    'print_admission_form': (
      en: 'Print Admission Form / داخلہ فارم پرنٹ کریں',
      ur: 'داخلہ فارم پرنٹ کریں'
    ),
    'share_admission_form': (
      en: 'Share Admission Form / داخلہ فارم بھیجیں',
      ur: 'داخلہ فارم بھیجیں'
    ),
    'no_applications': (
      en: 'No applications yet. / ابھی کوئی درخواست نہیں۔',
      ur: 'ابھی کوئی درخواست نہیں ہے۔'
    ),
    'admissions_admin_only': (
      en: 'Admissions are for admin/principal only. / داخلے صرف منتظم/پرنسپل کے لیے ہیں۔',
      ur: 'داخلے صرف منتظم/پرنسپل کے لیے ہیں۔'
    ),
    'next_free_roll_hint': (
      en: 'Next free roll in the class; you may change it.',
      ur: 'کلاس کا اگلا خالی رول نمبر؛ آپ بدل سکتے ہیں۔'
    ),
  };
}
