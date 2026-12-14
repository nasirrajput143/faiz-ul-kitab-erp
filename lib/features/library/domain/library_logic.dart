import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/features/library/data/models/library_book_model.dart';
import 'package:faiz_ul_kitab/features/library/data/models/library_issue_model.dart';

/// Phase 8 (Library) pure logic + setup detection.
///
/// Everything here is a pure function of its inputs so it is
/// unit-testable without a backend
/// (test/phase8d_library_test.dart). The tables only exist after
/// supabase/phase8_daily.sql has run; until then the Library screen
/// shows [phase8LibrarySetupUrdu] / [phase8LibrarySetupEnglish],
/// exactly like the Phase 6/7 graceful-degradation pattern.

/// Urdu-first message shown wherever the Library is needed but the
/// Phase 8 SQL has not run yet.
const String phase8LibrarySetupUrdu =
    'لائبریری کا نظام ابھی ڈیٹا بیس میں موجود نہیں ہے۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    'supabase/phase8_daily.sql فائل چلائیں، پھر دوبارہ کوشش کریں۔';

const String phase8LibrarySetupEnglish =
    'The Library is not set up in the database yet. '
    'Please ask the administrator to run '
    'supabase/phase8_daily.sql in the Supabase SQL Editor, '
    'then try again.';

/// Thrown when a Library feature is used before the Phase 8 SQL has
/// run. [friendlyError] passes the wording through unchanged.
class Phase8LibrarySetupException extends UserFacingException {
  const Phase8LibrarySetupException({
    super.urduMessage = phase8LibrarySetupUrdu,
    super.englishMessage = phase8LibrarySetupEnglish,
  });
}

/// Object names created by the Phase 8 SQL that the Library needs.
const List<String> phase8LibraryObjectNames = [
  'library_books',
  'library_issues',
  'library_fine_per_day',
];

/// True when [error] means a Phase 8 library table/column does not
/// exist yet (the SQL file has not run), as opposed to a real
/// failure such as an RLS denial (42501). Strict like the Phase 7
/// detector: the error must mention a library object, so a missing
/// table from another phase keeps naming its own SQL file.
bool isPhase8LibrarySetupMissing(Object? error) {
  if (error == null) return false;
  if (error is Phase8LibrarySetupException) return true;
  String? code;
  final text = StringBuffer(error.toString());
  if (error is PostgrestException) {
    code = error.code;
    text
      ..write(' ${error.message}')
      ..write(' ${error.details ?? ''}')
      ..write(' ${error.hint ?? ''}');
  }
  final lower = text.toString().toLowerCase();
  final mentionsLibraryObject =
      phase8LibraryObjectNames.any((name) => lower.contains(name));
  if (!mentionsLibraryObject) return false;
  if (code == '42P01' ||
      code == '42703' ||
      code == 'PGRST205' ||
      code == 'PGRST204') {
    return true;
  }
  return lower.contains('42p01') ||
      lower.contains('42703') ||
      lower.contains('pgrst205') ||
      lower.contains('pgrst204') ||
      lower.contains('does not exist') ||
      lower.contains('schema cache') ||
      lower.contains('could not find') ||
      (lower.contains('column') && lower.contains('not found')) ||
      (lower.contains('relation') && lower.contains('not found'));
}

// ---------------------------------------------------------------------------
// Dates
// ---------------------------------------------------------------------------

/// Strips the time part so due/overdue comparisons are day-exact:
/// a book due today is not overdue until tomorrow.
DateTime libraryDateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Default loan length offered by the issue form.
const int defaultLoanDays = 14;

DateTime defaultDueDate(DateTime issuedAt) =>
    libraryDateOnly(issuedAt).add(const Duration(days: defaultLoanDays));

/// 'd/m/yyyy' display, matching the rest of the app.
String libraryDisplayDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

// ---------------------------------------------------------------------------
// Availability
// ---------------------------------------------------------------------------

/// Copies of [bookId] currently out (issued, not yet returned).
int activeIssueCount(String bookId, Iterable<LibraryIssueModel> issues) =>
    issues.where((i) => i.bookId == bookId && i.isActive).length;

/// Copies on the shelf right now. Never negative: if total_copies
/// was lowered below the number out, availability reads 0.
int availableCopies(
  LibraryBookModel book,
  Iterable<LibraryIssueModel> issues,
) {
  final available = book.totalCopies - activeIssueCount(book.id, issues);
  return available < 0 ? 0 : available;
}

bool hasAvailableCopy(
  LibraryBookModel book,
  Iterable<LibraryIssueModel> issues,
) =>
    availableCopies(book, issues) > 0;

/// True when this member already has this exact book out — issuing
/// a second copy to the same person is blocked (return first).
bool memberHasBookOut(
  Iterable<LibraryIssueModel> issues, {
  required String bookId,
  required String memberType,
  required String memberId,
}) {
  final type = memberType.toLowerCase().trim();
  return issues.any(
    (i) =>
        i.isActive &&
        i.bookId == bookId &&
        i.memberType == type &&
        i.memberId == memberId,
  );
}

/// Why an issue attempt is allowed or blocked, with user wording.
class IssueCheck {
  final bool allowed;
  final String? urduReason;
  final String? englishReason;

  const IssueCheck.allowed()
      : allowed = true,
        urduReason = null,
        englishReason = null;

  const IssueCheck.blocked(
      {required this.urduReason, required this.englishReason})
      : allowed = false;
}

/// Validates an issue attempt against the loaded catalog/loans:
/// member + due date sane, a copy is on the shelf, and the member
/// does not already have this book out.
IssueCheck checkCanIssue({
  required LibraryBookModel book,
  required Iterable<LibraryIssueModel> issues,
  required String memberType,
  required String memberId,
  required DateTime issuedAt,
  required DateTime dueDate,
}) {
  final type = memberType.toLowerCase().trim();
  if ((type != 'student' && type != 'teacher') || memberId.isEmpty) {
    return const IssueCheck.blocked(
      urduReason: 'براہ کرم طالب علم یا استاد منتخب کریں۔',
      englishReason: 'Please select a student or teacher.',
    );
  }
  if (libraryDateOnly(dueDate).isBefore(libraryDateOnly(issuedAt))) {
    return const IssueCheck.blocked(
      urduReason: 'واپسی کی تاریخ اجراء کی تاریخ سے پہلے نہیں ہو سکتی۔',
      englishReason: 'Due date cannot be before the issue date.',
    );
  }
  if (!hasAvailableCopy(book, issues)) {
    return const IssueCheck.blocked(
      urduReason: 'اس کتاب کی کوئی کاپی اس وقت دستیاب نہیں ہے۔',
      englishReason: 'No copy of this book is available right now.',
    );
  }
  if (memberHasBookOut(
    issues,
    bookId: book.id,
    memberType: type,
    memberId: memberId,
  )) {
    return const IssueCheck.blocked(
      urduReason: 'یہ کتاب پہلے سے اسی رکن کے پاس ہے۔ پہلے واپس کریں۔',
      englishReason: 'This member already has this book. Return it first.',
    );
  }
  return const IssueCheck.allowed();
}

// ---------------------------------------------------------------------------
// Overdue + fine
// ---------------------------------------------------------------------------

/// Whole days [issue] is/was late as of [asOf] (return date when
/// returned, otherwise today). Due today = 0, never negative.
int daysOverdue(LibraryIssueModel issue, {DateTime? asOf}) {
  final end = libraryDateOnly(issue.returnedAt ?? asOf ?? DateTime.now());
  final due = libraryDateOnly(issue.dueDate);
  final days = end.difference(due).inDays;
  return days < 0 ? 0 : days;
}

bool isOverdue(LibraryIssueModel issue, {DateTime? asOf}) =>
    issue.isActive && daysOverdue(issue, asOf: asOf) > 0;

/// Active loans past their due date, most overdue first.
List<LibraryIssueModel> overdueIssues(
  Iterable<LibraryIssueModel> issues, {
  DateTime? asOf,
}) {
  final list = issues.where((i) => isOverdue(i, asOf: asOf)).toList();
  list.sort((a, b) => a.dueDate.compareTo(b.dueDate));
  return list;
}

/// Fine for returning [issue] on [returnDate] at [finePerDay].
/// The fine is OFF by default: a per-day rate of 0 (or less) always
/// yields 0, and returning on/before the due date yields 0.
double computeFine({
  required LibraryIssueModel issue,
  required DateTime returnDate,
  required double finePerDay,
}) {
  if (finePerDay <= 0) return 0;
  final late = libraryDateOnly(returnDate)
      .difference(libraryDateOnly(issue.dueDate))
      .inDays;
  if (late <= 0) return 0;
  return late * finePerDay;
}

/// Fine that would apply if an active loan were returned today —
/// shown on the overdue list. 0 when the fine is off.
double projectedFine(
  LibraryIssueModel issue, {
  required double finePerDay,
  DateTime? asOf,
}) {
  if (issue.isReturned) return issue.fineAmount;
  return computeFine(
    issue: issue,
    returnDate: asOf ?? DateTime.now(),
    finePerDay: finePerDay,
  );
}

/// Total unpaid fines across [issues].
double totalUnpaidFines(Iterable<LibraryIssueModel> issues) => issues
    .where((i) => i.hasUnpaidFine)
    .fold(0.0, (sum, i) => sum + i.fineAmount);

// ---------------------------------------------------------------------------
// Search + history
// ---------------------------------------------------------------------------

/// Catalog search over title/author/category/isbn/shelf
/// (case-insensitive substring). Empty query returns everything.
List<LibraryBookModel> searchBooks(
  Iterable<LibraryBookModel> books,
  String query,
) {
  final q = query.toLowerCase().trim();
  if (q.isEmpty) return List.of(books);
  bool hit(String? value) => value != null && value.toLowerCase().contains(q);
  return books
      .where(
        (b) =>
            hit(b.title) ||
            hit(b.author) ||
            hit(b.category) ||
            hit(b.isbn) ||
            hit(b.shelf),
      )
      .toList();
}

/// Distinct categories present in the catalog, sorted — feeds the
/// category filter chips.
List<String> bookCategories(Iterable<LibraryBookModel> books) {
  final categories = <String>{
    for (final b in books)
      if (b.category != null && b.category!.trim().isNotEmpty)
        b.category!.trim(),
  }.toList()
    ..sort();
  return categories;
}

/// One member's full loan history, newest first.
List<LibraryIssueModel> memberHistory(
  Iterable<LibraryIssueModel> issues, {
  required String memberType,
  required String memberId,
}) {
  final type = memberType.toLowerCase().trim();
  final list = issues
      .where((i) => i.memberType == type && i.memberId == memberId)
      .toList();
  list.sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
  return list;
}

/// Loans of one book, newest first (book detail / history).
List<LibraryIssueModel> bookHistory(
  Iterable<LibraryIssueModel> issues,
  String bookId,
) {
  final list = issues.where((i) => i.bookId == bookId).toList();
  list.sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
  return list;
}

/// Validates catalog form fields. Returns an Urdu+EN problem or
/// null when the book can be saved. [activeOut] guards lowering
/// total copies below the number currently issued.
({String urdu, String english})? validateBook({
  required String title,
  required int totalCopies,
  int activeOut = 0,
}) {
  if (title.trim().isEmpty) {
    return (
      urdu: 'کتاب کا عنوان لازمی ہے۔',
      english: 'Book title is required.',
    );
  }
  if (totalCopies < 0) {
    return (
      urdu: 'کاپیوں کی تعداد منفی نہیں ہو سکتی۔',
      english: 'Total copies cannot be negative.',
    );
  }
  if (totalCopies < activeOut) {
    return (
      urdu: 'اس کتاب کی $activeOut کاپیاں اس وقت جاری ہیں؛ '
          'کل کاپیاں اس سے کم نہیں ہو سکتیں۔',
      english: '$activeOut copies of this book are currently issued; '
          'total copies cannot be lower than that.',
    );
  }
  return null;
}

/// Roles that manage the library (catalog + issue/return), matching
/// the Phase 8 RLS: admin/principal/teacher.
bool canManageLibrary(String role) {
  final r = role.toLowerCase().trim();
  return r == 'admin' || r == 'principal' || r == 'teacher';
}

/// Roles that may change the fine-per-day setting (institution
/// settings RLS: admin/principal).
bool canEditLibraryFine(String role) {
  final r = role.toLowerCase().trim();
  return r == 'admin' || r == 'principal';
}
