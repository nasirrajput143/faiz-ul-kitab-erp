import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/library/data/models/library_book_model.dart';
import 'package:faiz_ul_kitab/features/library/data/models/library_issue_model.dart';
import 'package:faiz_ul_kitab/features/library/domain/library_logic.dart';

/// A selectable library member for the issue picker / history.
class LibraryMemberOption {
  final String id;
  final String name;

  /// Roll number (student) / employee id (teacher), may be empty.
  final String code;
  final String memberType; // 'student' | 'teacher'

  const LibraryMemberOption({
    required this.id,
    required this.name,
    this.code = '',
    required this.memberType,
  });

  String get label => code.isEmpty ? name : '$name ($code)';
}

abstract class LibraryRemoteDataSource {
  Future<List<LibraryBookModel>> getBooks();
  Future<void> createBook(LibraryBookModel book);
  Future<void> updateBook(LibraryBookModel book);

  /// Deletes a catalog entry. Blocked (friendly error) while copies
  /// are out or any loan history exists — history must never vanish.
  Future<void> deleteBook(String id);

  /// All loans RLS lets the caller see, newest first. Managers
  /// (admin/principal/teacher) see everything; a student sees their
  /// own, a parent their linked children's.
  Future<List<LibraryIssueModel>> getIssues();

  /// Issues a book after re-checking availability against fresh
  /// data (two desks issuing the last copy at once: the second
  /// attempt is refused with a friendly message).
  Future<void> issueBook(LibraryIssueModel issue);

  /// Returns a loan: stamps returned_at and the computed fine
  /// (0 when the fine is off). [finePaid] records cash taken at the
  /// desk in the same step.
  Future<LibraryIssueModel> returnBook({
    required LibraryIssueModel issue,
    required double finePerDay,
    bool finePaid = false,
    DateTime? returnDate,
  });

  Future<void> markFinePaid(String issueId);

  Future<List<LibraryMemberOption>> listStudentsForPicker();
  Future<List<LibraryMemberOption>> listTeachersForPicker();

  /// Fine per overdue day from institution_settings
  /// (`library_fine_per_day`, Phase 8 SQL). 0 = fine OFF (default).
  /// Reads as 0 before the SQL runs.
  Future<double> getFinePerDay();

  /// Admin/principal only (institution settings RLS).
  Future<void> setFinePerDay(double amount);

  String? get currentUserId;
}

/// Library backed by the real Supabase `library_books` /
/// `library_issues` tables (Phase 8 SQL). Missing-table errors are
/// rethrown as [Phase8LibrarySetupException] so the screen shows
/// the Urdu+EN setup message naming supabase/phase8_daily.sql.
class LibraryRemoteDataSourceImpl implements LibraryRemoteDataSource {
  final SupabaseClientService? supabaseService;

  LibraryRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      if (isPhase8LibrarySetupMissing(e)) {
        throw const Phase8LibrarySetupException();
      }
      rethrow;
    }
  }

  // -------------------------------------------------------------------------
  // Catalog
  // -------------------------------------------------------------------------

  @override
  Future<List<LibraryBookModel>> getBooks() {
    return _guard(() async {
      final data = await _client.from('library_books').select().order('title');
      return (data as List)
          .map((item) =>
              LibraryBookModel.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    });
  }

  @override
  Future<void> createBook(LibraryBookModel book) {
    return _guard(() async {
      _validate(book);
      await _client
          .from('library_books')
          .insert(book.toSupabaseJson()..remove('id'));
    });
  }

  @override
  Future<void> updateBook(LibraryBookModel book) {
    return _guard(() async {
      _validate(book);
      if (!isUuidValue(book.id)) {
        throw ArgumentError('Cannot update a book without a valid id.');
      }
      // Lowering total copies below the number out would make
      // availability negative — refuse with a clear message.
      final issues = await getIssues();
      final problem = validateBook(
        title: book.title,
        totalCopies: book.totalCopies,
        activeOut: activeIssueCount(book.id, issues),
      );
      if (problem != null) {
        throw UserFacingException(
          urduMessage: problem.urdu,
          englishMessage: problem.english,
        );
      }
      final updated = await _client
          .from('library_books')
          .update(book.toSupabaseJson()..remove('id'))
          .eq('id', book.id)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
            'Book was not updated. You may not have permission to edit it.');
      }
    });
  }

  @override
  Future<void> deleteBook(String id) {
    return _guard(() async {
      if (!isUuidValue(id)) {
        throw ArgumentError('Cannot delete a book without a valid id.');
      }
      final history = await _client
          .from('library_issues')
          .select('id, returned_at')
          .eq('book_id', id);
      final rows = history as List;
      if (rows.any((r) => (r as Map)['returned_at'] == null)) {
        throw const UserFacingException(
          urduMessage: 'اس کتاب کی کاپیاں ابھی جاری ہیں؛ '
              'پہلے واپس لیں، پھر حذف کریں۔',
          englishMessage:
              'Copies of this book are still issued. Return them first.',
        );
      }
      if (rows.isNotEmpty) {
        throw const UserFacingException(
          urduMessage:
              'اس کتاب کا اجراء ریکارڈ موجود ہے، اس لیے حذف نہیں ہو سکتی۔ '
              'کاپیوں کی تعداد صفر کر دیں۔',
          englishMessage: 'This book has loan history and cannot be deleted. '
              'Set its total copies to 0 instead.',
        );
      }
      final deleted = await _client
          .from('library_books')
          .delete()
          .eq('id', id)
          .select('id');
      if ((deleted as List).isEmpty) {
        throw StateError(
            'Book was not deleted. You may not have permission to delete it.');
      }
    });
  }

  void _validate(LibraryBookModel book) {
    final problem =
        validateBook(title: book.title, totalCopies: book.totalCopies);
    if (problem != null) {
      throw UserFacingException(
        urduMessage: problem.urdu,
        englishMessage: problem.english,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Issues / returns
  // -------------------------------------------------------------------------

  @override
  Future<List<LibraryIssueModel>> getIssues() {
    return _guard(() async {
      final data = await _client
          .from('library_issues')
          .select()
          .order('issued_at', ascending: false);
      return (data as List)
          .map((item) => LibraryIssueModel.fromJson(
              Map<String, dynamic>.from(item as Map)))
          .toList();
    });
  }

  @override
  Future<void> issueBook(LibraryIssueModel issue) {
    return _guard(() async {
      // Fresh read so availability/duplicate checks use current
      // data, not whatever the screen loaded earlier.
      final books = await getBooks();
      final book = books.where((b) => b.id == issue.bookId).firstOrNull;
      if (book == null) {
        throw const UserFacingException(
          urduMessage:
              'یہ کتاب کیٹلاگ میں نہیں ملی۔ فہرست تازہ کر کے دوبارہ کوشش کریں۔',
          englishMessage:
              'This book was not found in the catalog. Refresh and try again.',
        );
      }
      final issues = await getIssues();
      final check = checkCanIssue(
        book: book,
        issues: issues,
        memberType: issue.memberType,
        memberId: issue.memberId,
        issuedAt: issue.issuedAt,
        dueDate: issue.dueDate,
      );
      if (!check.allowed) {
        throw UserFacingException(
          urduMessage: check.urduReason!,
          englishMessage: check.englishReason!,
        );
      }
      await _client
          .from('library_issues')
          .insert(issue.toSupabaseJson()..remove('id'));
    });
  }

  @override
  Future<LibraryIssueModel> returnBook({
    required LibraryIssueModel issue,
    required double finePerDay,
    bool finePaid = false,
    DateTime? returnDate,
  }) {
    return _guard(() async {
      if (!isUuidValue(issue.id)) {
        throw ArgumentError('Cannot return a loan without a valid id.');
      }
      if (issue.isReturned) {
        throw const UserFacingException(
          urduMessage: 'یہ کتاب پہلے ہی واپس ہو چکی ہے۔',
          englishMessage: 'This book has already been returned.',
        );
      }
      final when = returnDate ?? DateTime.now();
      final fine = computeFine(
        issue: issue,
        returnDate: when,
        finePerDay: finePerDay,
      );
      final updated = await _client
          .from('library_issues')
          .update({
            'returned_at': when.toUtc().toIso8601String(),
            'fine_amount': fine,
            'fine_paid': fine <= 0 ? true : finePaid,
          })
          .eq('id', issue.id)
          .isFilter('returned_at', null)
          .select();
      final rows = updated as List;
      if (rows.isEmpty) {
        throw StateError(
            'Return was not saved. It may already be returned, or you '
            'may not have permission.');
      }
      return LibraryIssueModel.fromJson(
          Map<String, dynamic>.from(rows.first as Map));
    });
  }

  @override
  Future<void> markFinePaid(String issueId) {
    return _guard(() async {
      if (!isUuidValue(issueId)) {
        throw ArgumentError('Cannot update a loan without a valid id.');
      }
      final updated = await _client
          .from('library_issues')
          .update({'fine_paid': true})
          .eq('id', issueId)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
            'Fine was not marked paid. You may not have permission.');
      }
    });
  }

  // -------------------------------------------------------------------------
  // Pickers
  // -------------------------------------------------------------------------

  @override
  Future<List<LibraryMemberOption>> listStudentsForPicker() async {
    // is_active is nullable on legacy rows (null = active), so
    // filter client-side instead of .eq('is_active', true).
    final rows = await _client
        .from('students')
        .select('id, full_name, roll_number, is_active')
        .order('full_name');
    return [
      for (final row in rows as List)
        if ((row as Map)['is_active'] != false)
          LibraryMemberOption(
            id: row['id'].toString(),
            name: row['full_name']?.toString() ?? '',
            code: row['roll_number']?.toString() ?? '',
            memberType: 'student',
          ),
    ];
  }

  @override
  Future<List<LibraryMemberOption>> listTeachersForPicker() async {
    final rows = await _client
        .from('teachers')
        .select('id, name, employee_id, status')
        .order('name');
    return [
      for (final row in rows as List)
        if (((row as Map)['status']?.toString() ?? 'Active').toLowerCase() ==
            'active')
          LibraryMemberOption(
            id: row['id'].toString(),
            name: row['name']?.toString() ?? '',
            code: row['employee_id']?.toString() ?? '',
            memberType: 'teacher',
          ),
    ];
  }

  // -------------------------------------------------------------------------
  // Fine setting (institution_settings.library_fine_per_day)
  // -------------------------------------------------------------------------

  @override
  Future<double> getFinePerDay() async {
    try {
      final rows = await _client
          .from('institution_settings')
          .select('library_fine_per_day')
          .limit(1);
      final list = rows as List;
      if (list.isEmpty) return 0;
      final value = (list.first as Map)['library_fine_per_day'];
      return (value as num?)?.toDouble() ?? 0;
    } catch (_) {
      // Pre-Phase-8 column (or no settings row): fine stays OFF.
      return 0;
    }
  }

  @override
  Future<void> setFinePerDay(double amount) {
    return _guard(() async {
      if (amount < 0) {
        throw const UserFacingException(
          urduMessage: 'جرمانہ منفی نہیں ہو سکتا۔ صفر کا مطلب ہے جرمانہ بند۔',
          englishMessage:
              'Fine cannot be negative. Zero means the fine is off.',
        );
      }
      final rows =
          await _client.from('institution_settings').select('id').limit(1);
      final list = rows as List;
      if (list.isEmpty) {
        throw const UserFacingException(
          urduMessage: 'ادارے کی ترتیبات ابھی محفوظ نہیں ہیں۔ '
              'پہلے ترتیبات میں ادارے کی معلومات محفوظ کریں۔',
          englishMessage:
              'Institution settings are not saved yet. Save them in '
              'Settings first.',
        );
      }
      final id = (list.first as Map)['id'].toString();
      final updated = await _client
          .from('institution_settings')
          .update({'library_fine_per_day': amount})
          .eq('id', id)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
            'Fine setting was not saved. Only admin/principal can change it.');
      }
    });
  }
}
