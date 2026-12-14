import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/features/library/data/models/library_book_model.dart';
import 'package:faiz_ul_kitab/features/library/data/models/library_issue_model.dart';
import 'package:faiz_ul_kitab/features/library/domain/library_logic.dart';

/// Phase 8D (Library) pure-logic tests: availability, issue checks,
/// overdue/fine maths, search/history, model round-trips and the
/// pre-SQL setup detection. No backend needed.
void main() {
  const book = LibraryBookModel(
    id: 'book-1',
    title: 'Sahih al-Bukhari',
    author: 'Imam Bukhari',
    category: 'Hadith',
    isbn: '978-1',
    totalCopies: 3,
    shelf: 'A1',
  );
  const otherBook = LibraryBookModel(
    id: 'book-2',
    title: 'Riyad as-Salihin',
    author: 'Imam Nawawi',
    category: 'Hadith',
    totalCopies: 1,
  );

  LibraryIssueModel issue({
    String id = 'issue-1',
    String bookId = 'book-1',
    String memberType = 'student',
    String memberId = 'student-1',
    String memberName = 'Ahmed',
    DateTime? issuedAt,
    DateTime? dueDate,
    DateTime? returnedAt,
    double fineAmount = 0,
    bool finePaid = false,
  }) {
    return LibraryIssueModel(
      id: id,
      bookId: bookId,
      memberType: memberType,
      memberId: memberId,
      memberName: memberName,
      issuedAt: issuedAt ?? DateTime(2026, 12, 1),
      dueDate: dueDate ?? DateTime(2026, 12, 15),
      returnedAt: returnedAt,
      fineAmount: fineAmount,
      finePaid: finePaid,
    );
  }

  group('availability', () {
    test('available = total - active issues of that book only', () {
      final issues = [
        issue(id: 'a'),
        issue(id: 'b', memberId: 'student-2'),
        issue(id: 'c', returnedAt: DateTime(2026, 12, 10)),
        issue(id: 'd', bookId: 'book-2'),
      ];
      expect(activeIssueCount('book-1', issues), 2);
      expect(availableCopies(book, issues), 1);
      expect(hasAvailableCopy(book, issues), isTrue);
      expect(availableCopies(otherBook, issues), 0);
      expect(hasAvailableCopy(otherBook, issues), isFalse);
    });

    test('availability never goes negative', () {
      final issues = [
        issue(id: 'a'),
        issue(id: 'b', memberId: 's2'),
        issue(id: 'c', memberId: 's3'),
        issue(id: 'd', memberId: 's4'),
      ];
      expect(availableCopies(book, issues), 0);
    });
  });

  group('checkCanIssue', () {
    final issuedAt = DateTime(2026, 12, 14);
    final due = defaultDueDate(issuedAt);

    test('default loan is 14 days', () {
      expect(due, DateTime(2026, 12, 28));
    });

    test('allows a normal issue', () {
      final check = checkCanIssue(
        book: book,
        issues: const [],
        memberType: 'student',
        memberId: 'student-1',
        issuedAt: issuedAt,
        dueDate: due,
      );
      expect(check.allowed, isTrue);
    });

    test('blocks when no copy is available', () {
      final check = checkCanIssue(
        book: otherBook,
        issues: [issue(bookId: 'book-2')],
        memberType: 'teacher',
        memberId: 'teacher-1',
        issuedAt: issuedAt,
        dueDate: due,
      );
      expect(check.allowed, isFalse);
      expect(check.englishReason, contains('No copy'));
      expect(check.urduReason, isNotEmpty);
    });

    test('blocks a second copy to the same member', () {
      final check = checkCanIssue(
        book: book,
        issues: [issue()],
        memberType: 'student',
        memberId: 'student-1',
        issuedAt: issuedAt,
        dueDate: due,
      );
      expect(check.allowed, isFalse);
      expect(check.englishReason, contains('already has'));
      // Same person id but the other member type is a different member.
      final teacherCheck = checkCanIssue(
        book: book,
        issues: [issue()],
        memberType: 'teacher',
        memberId: 'student-1',
        issuedAt: issuedAt,
        dueDate: due,
      );
      expect(teacherCheck.allowed, isTrue);
      // Returned copy no longer blocks.
      final afterReturn = checkCanIssue(
        book: book,
        issues: [issue(returnedAt: DateTime(2026, 12, 10))],
        memberType: 'student',
        memberId: 'student-1',
        issuedAt: issuedAt,
        dueDate: due,
      );
      expect(afterReturn.allowed, isTrue);
    });

    test('blocks missing member and reversed dates', () {
      expect(
        checkCanIssue(
          book: book,
          issues: const [],
          memberType: 'parent',
          memberId: 'x',
          issuedAt: issuedAt,
          dueDate: due,
        ).allowed,
        isFalse,
      );
      expect(
        checkCanIssue(
          book: book,
          issues: const [],
          memberType: 'student',
          memberId: '',
          issuedAt: issuedAt,
          dueDate: due,
        ).allowed,
        isFalse,
      );
      expect(
        checkCanIssue(
          book: book,
          issues: const [],
          memberType: 'student',
          memberId: 'student-1',
          issuedAt: issuedAt,
          dueDate: DateTime(2026, 12, 13),
        ).allowed,
        isFalse,
      );
      // Due the same day as issue is allowed.
      expect(
        checkCanIssue(
          book: book,
          issues: const [],
          memberType: 'student',
          memberId: 'student-1',
          issuedAt: issuedAt,
          dueDate: issuedAt,
        ).allowed,
        isTrue,
      );
    });
  });

  group('overdue + fine', () {
    final loan = issue(dueDate: DateTime(2026, 12, 15));

    test('due today is not overdue; tomorrow is 1 day late', () {
      expect(isOverdue(loan, asOf: DateTime(2026, 12, 15, 23, 59)), isFalse);
      expect(daysOverdue(loan, asOf: DateTime(2026, 12, 15)), 0);
      expect(isOverdue(loan, asOf: DateTime(2026, 12, 16)), isTrue);
      expect(daysOverdue(loan, asOf: DateTime(2026, 12, 20)), 5);
      expect(daysOverdue(loan, asOf: DateTime(2026, 12, 1)), 0);
    });

    test('returned loans are never overdue; lateness freezes at return', () {
      final returned = issue(
        dueDate: DateTime(2026, 12, 15),
        returnedAt: DateTime(2026, 12, 18),
      );
      expect(isOverdue(returned, asOf: DateTime(2027, 1, 1)), isFalse);
      expect(daysOverdue(returned, asOf: DateTime(2027, 1, 1)), 3);
    });

    test('fine is OFF by default (rate 0)', () {
      expect(
        computeFine(
          issue: loan,
          returnDate: DateTime(2027, 2, 1),
          finePerDay: 0,
        ),
        0,
      );
      expect(
        computeFine(
          issue: loan,
          returnDate: DateTime(2027, 2, 1),
          finePerDay: -5,
        ),
        0,
      );
    });

    test('fine = late days x rate; on-time return is free', () {
      expect(
        computeFine(
          issue: loan,
          returnDate: DateTime(2026, 12, 15),
          finePerDay: 10,
        ),
        0,
      );
      expect(
        computeFine(
          issue: loan,
          returnDate: DateTime(2026, 12, 14),
          finePerDay: 10,
        ),
        0,
      );
      expect(
        computeFine(
          issue: loan,
          returnDate: DateTime(2026, 12, 20),
          finePerDay: 10,
        ),
        50,
      );
      expect(
        computeFine(
          issue: loan,
          returnDate: DateTime(2026, 12, 16, 9),
          finePerDay: 2.5,
        ),
        2.5,
      );
    });

    test('overdue list: active + late only, most overdue first', () {
      final issues = [
        issue(id: 'late-2', dueDate: DateTime(2026, 12, 10)),
        issue(id: 'not-yet', dueDate: DateTime(2026, 12, 20)),
        issue(id: 'late-1', dueDate: DateTime(2026, 12, 5)),
        issue(
          id: 'returned-late',
          dueDate: DateTime(2026, 12, 1),
          returnedAt: DateTime(2026, 12, 9),
        ),
      ];
      final overdue = overdueIssues(issues, asOf: DateTime(2026, 12, 14));
      expect(overdue.map((i) => i.id), ['late-1', 'late-2']);
    });

    test('projected fine and unpaid totals', () {
      expect(
        projectedFine(loan, finePerDay: 10, asOf: DateTime(2026, 12, 18)),
        30,
      );
      final returnedWithFine = issue(
        returnedAt: DateTime(2026, 12, 18),
        fineAmount: 30,
      );
      expect(
        projectedFine(returnedWithFine,
            finePerDay: 10, asOf: DateTime(2027, 1, 1)),
        30,
      );
      expect(
        totalUnpaidFines([
          returnedWithFine,
          issue(id: 'paid', fineAmount: 20, finePaid: true),
          issue(id: 'none'),
        ]),
        30,
      );
    });
  });

  group('search, categories, history', () {
    final books = [
      book,
      otherBook,
      const LibraryBookModel(
        id: 'book-3',
        title: 'Tafsir Ibn Kathir',
        category: 'Tafsir',
        totalCopies: 2,
        shelf: 'B2',
      ),
    ];

    test('search matches title/author/category/isbn/shelf', () {
      expect(searchBooks(books, '').length, 3);
      expect(searchBooks(books, 'bukhari').single.id, 'book-1');
      expect(searchBooks(books, 'NAWAWI').single.id, 'book-2');
      expect(searchBooks(books, 'hadith').length, 2);
      expect(searchBooks(books, '978').single.id, 'book-1');
      expect(searchBooks(books, 'b2').single.id, 'book-3');
      expect(searchBooks(books, 'xyz'), isEmpty);
    });

    test('categories are distinct and sorted', () {
      expect(bookCategories(books), ['Hadith', 'Tafsir']);
    });

    test('member and book history are newest first and scoped', () {
      final issues = [
        issue(id: 'old', issuedAt: DateTime(2026, 11, 1)),
        issue(id: 'new', issuedAt: DateTime(2026, 12, 1)),
        issue(id: 'other-member', memberId: 'student-2'),
        issue(id: 'other-book', bookId: 'book-2', memberId: 'student-3'),
      ];
      expect(
        memberHistory(issues, memberType: 'student', memberId: 'student-1')
            .map((i) => i.id),
        ['new', 'old'],
      );
      expect(
        bookHistory(issues, 'book-1').map((i) => i.id),
        containsAll(['old', 'new', 'other-member']),
      );
      expect(bookHistory(issues, 'book-2').single.id, 'other-book');
    });
  });

  group('validateBook + roles', () {
    test('title required, copies sane, not below copies out', () {
      expect(validateBook(title: '  ', totalCopies: 1), isNotNull);
      expect(validateBook(title: 'X', totalCopies: -1), isNotNull);
      expect(
        validateBook(title: 'X', totalCopies: 1, activeOut: 2),
        isNotNull,
      );
      expect(validateBook(title: 'X', totalCopies: 2, activeOut: 2), isNull);
      expect(validateBook(title: 'X', totalCopies: 0), isNull);
    });

    test('manage = admin/principal/teacher; fine edit = admin/principal', () {
      for (final role in ['admin', 'principal', 'teacher', 'Teacher']) {
        expect(canManageLibrary(role), isTrue, reason: role);
      }
      for (final role in ['student', 'parent', 'accountant', '']) {
        expect(canManageLibrary(role), isFalse, reason: role);
      }
      expect(canEditLibraryFine('admin'), isTrue);
      expect(canEditLibraryFine('principal'), isTrue);
      expect(canEditLibraryFine('teacher'), isFalse);
    });
  });

  group('models', () {
    test('book json round-trip and empty-string nulling', () {
      final parsed = LibraryBookModel.fromJson({
        'id': 'b1',
        'title': 'Noorani Qaida',
        'author': '',
        'category': 'Quran',
        'isbn': null,
        'total_copies': 25,
        'shelf': 'C1',
        'created_at': '2026-12-14T10:00:00Z',
      });
      expect(parsed.author, isNull);
      expect(parsed.totalCopies, 25);
      final json = parsed.toSupabaseJson();
      expect(json['title'], 'Noorani Qaida');
      expect(json['author'], isNull);
      expect(json['total_copies'], 25);
    });

    test('issue json round-trip, defaults and date-only due date', () {
      final parsed = LibraryIssueModel.fromJson({
        'id': 'i1',
        'book_id': 'b1',
        'member_type': 'Teacher',
        'member_id': 't1',
        'member_name': 'Ustad Sahib',
        'issued_at': '2026-12-01T09:00:00Z',
        'due_date': '2026-12-15',
        'returned_at': null,
        'fine_amount': 0,
        'fine_paid': false,
        'created_by': 'admin-1',
      });
      expect(parsed.memberType, 'teacher');
      expect(parsed.isActive, isTrue);
      expect(parsed.dueDate, DateTime(2026, 12, 15));
      final json = parsed.toSupabaseJson();
      expect(json['due_date'], '2026-12-15');
      expect(json['returned_at'], isNull);
      expect(json['created_by'], 'admin-1');

      final bare = LibraryIssueModel.fromJson({
        'book_id': 'b1',
        'member_id': 's1',
      });
      expect(bare.memberType, 'student');
      expect(bare.fineAmount, 0);
      expect(bare.finePaid, isFalse);
    });
  });

  group('setup detection', () {
    test('missing library table names the Phase 8 SQL', () {
      expect(
        isPhase8LibrarySetupMissing(
          const PostgrestException(
            message: "Could not find the table 'public.library_books' "
                'in the schema cache',
            code: 'PGRST205',
          ),
        ),
        isTrue,
      );
      expect(
        isPhase8LibrarySetupMissing(
          const PostgrestException(
            message: 'column institution_settings.library_fine_per_day '
                'does not exist',
            code: '42703',
          ),
        ),
        isTrue,
      );
      expect(
        isPhase8LibrarySetupMissing(const Phase8LibrarySetupException()),
        isTrue,
      );
      expect(phase8LibrarySetupUrdu, contains('phase8_daily.sql'));
      expect(phase8LibrarySetupEnglish, contains('phase8_daily.sql'));
    });

    test('RLS denial and other phases are not setup errors', () {
      expect(
        isPhase8LibrarySetupMissing(
          const PostgrestException(
            message: 'permission denied for table library_books',
            code: '42501',
          ),
        ),
        isFalse,
      );
      expect(
        isPhase8LibrarySetupMissing(
          const PostgrestException(
            message: "Could not find the table 'public.calendar_events' "
                'in the schema cache',
            code: 'PGRST205',
          ),
        ),
        isFalse,
      );
      expect(isPhase8LibrarySetupMissing(null), isFalse);
      expect(isPhase8LibrarySetupMissing(Exception('network')), isFalse);
    });
  });
}
