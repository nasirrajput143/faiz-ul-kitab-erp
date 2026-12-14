import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/library/data/datasources/library_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/library/data/models/library_book_model.dart';
import 'package:faiz_ul_kitab/features/library/data/models/library_issue_model.dart';
import 'package:faiz_ul_kitab/features/library/domain/library_logic.dart';

/// Library (Phase 8): catalog CRUD + search, issue/return for
/// students and teachers, overdue list, member history, and the
/// optional per-day fine (OFF by default; admin/principal set it
/// here, stored in institution_settings.library_fine_per_day).
///
/// admin/principal/teacher manage; student/parent see the catalog
/// and their own (or their children's) loans — RLS scopes the
/// reads, this page only hides the manage actions.
///
/// Route: '/library' (all roles). Before
/// supabase/phase8_daily.sql runs, shows the Urdu+EN setup message.
class LibraryPage extends StatefulWidget {
  final LibraryRemoteDataSource? dataSource;

  const LibraryPage({super.key, this.dataSource});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late final LibraryRemoteDataSource _dataSource =
      widget.dataSource ?? LibraryRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  String _role = '';
  List<LibraryBookModel> _books = [];
  List<LibraryIssueModel> _issues = [];
  double _finePerDay = 0;
  String _search = '';
  String? _category;

  bool get _canManage => canManageLibrary(_role);
  bool get _canEditFine => canEditLibraryFine(_role);

  Map<String, LibraryBookModel> get _bookById =>
      {for (final b in _books) b.id: b};

  @override
  void initState() {
    super.initState();
    _load();
  }

  ({String role, String? userId}) _auth() {
    try {
      final state = context.read<AuthBloc>().state;
      if (state is AuthenticatedState) {
        return (role: state.user.role.name, userId: state.user.id);
      }
    } catch (_) {
      // No AuthBloc above this widget (tests).
    }
    return (role: '', userId: null);
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      _role = _auth().role;
      final books = await _dataSource.getBooks();
      final issues = await _dataSource.getIssues();
      final fine = await _dataSource.getFinePerDay();
      if (!mounted) return;
      setState(() {
        _books = books;
        _issues = issues;
        _finePerDay = fine;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyErrorMessage(e, action: 'load library');
        _isLoading = false;
      });
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      _snack(done);
      await _load();
    } catch (e) {
      _snack(friendlyErrorMessage(e, action: 'library'));
    }
  }

  // -------------------------------------------------------------------------
  // Actions
  // -------------------------------------------------------------------------

  Future<void> _openBookForm([LibraryBookModel? book]) async {
    final saved = await showDialog<LibraryBookModel>(
      context: context,
      builder: (_) => _BookFormDialog(book: book),
    );
    if (saved == null) return;
    await _run(
      () => book == null
          ? _dataSource.createBook(saved)
          : _dataSource.updateBook(saved),
      'Book saved / کتاب محفوظ ہو گئی',
    );
  }

  Future<void> _deleteBook(LibraryBookModel book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Book? / کتاب حذف کریں؟'),
        content: Text('"${book.title}" will be removed from the catalog.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel / منسوخ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete / حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(
      () => _dataSource.deleteBook(book.id),
      'Book deleted / کتاب حذف ہو گئی',
    );
  }

  Future<void> _openIssueForm({LibraryBookModel? book}) async {
    final issue = await showDialog<LibraryIssueModel>(
      context: context,
      builder: (_) => _IssueFormDialog(
        dataSource: _dataSource,
        books: _books,
        issues: _issues,
        initialBook: book,
        createdBy: _dataSource.currentUserId,
      ),
    );
    if (issue == null) return;
    await _run(
      () => _dataSource.issueBook(issue),
      'Book issued / کتاب جاری ہو گئی',
    );
  }

  Future<void> _returnIssue(LibraryIssueModel issue) async {
    final fine = computeFine(
      issue: issue,
      returnDate: DateTime.now(),
      finePerDay: _finePerDay,
    );
    var finePaid = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Return Book? / کتاب واپس کریں؟'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_bookById[issue.bookId]?.title ?? 'Book'} — '
                '${issue.memberName}',
              ),
              const SizedBox(height: 8),
              Text(
                'Due / واپسی کی تاریخ: ${libraryDisplayDate(issue.dueDate)}'
                '${daysOverdue(issue) > 0 ? ' (${daysOverdue(issue)} days late / دن تاخیر)' : ''}',
              ),
              if (fine > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Fine / جرمانہ: Rs ${fine.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red.shade700,
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: finePaid,
                  onChanged: (v) => setDialogState(() => finePaid = v ?? false),
                  title: const Text('Fine paid now / جرمانہ وصول ہو گیا'),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel / منسوخ'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Return / واپس'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    await _run(
      () async {
        await _dataSource.returnBook(
          issue: issue,
          finePerDay: _finePerDay,
          finePaid: finePaid,
        );
      },
      'Book returned / کتاب واپس ہو گئی',
    );
  }

  Future<void> _openFineSettings() async {
    final controller = TextEditingController(
      text: _finePerDay == 0 ? '' : _finePerDay.toStringAsFixed(0),
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Library Fine / لائبریری جرمانہ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Fine per overdue day (Rs). Leave 0 / empty to keep '
              'the fine OFF (default).\n'
              'فی دن تاخیر جرمانہ (روپے)۔ صفر رکھنے سے جرمانہ بند رہے گا۔',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Rs per day / روپے فی دن',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel / منسوخ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save / محفوظ'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final amount = double.tryParse(controller.text.trim()) ?? 0;
    await _run(
      () => _dataSource.setFinePerDay(amount),
      amount <= 0
          ? 'Fine turned OFF / جرمانہ بند کر دیا گیا'
          : 'Fine set / جرمانہ مقرر ہو گیا',
    );
  }

  void _showMemberHistory(LibraryIssueModel issue) {
    final history = memberHistory(
      _issues,
      memberType: issue.memberType,
      memberId: issue.memberId,
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _HistorySheet(
        title: issue.memberName,
        subtitle: issue.memberType == 'teacher'
            ? 'Teacher / استاد'
            : 'Student / طالب علم',
        issues: history,
        bookById: _bookById,
        finePerDay: _finePerDay,
      ),
    );
  }

  void _showBookHistory(LibraryBookModel book) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _HistorySheet(
        title: book.title,
        subtitle: [
          if (book.author != null) book.author!,
          '${availableCopies(book, _issues)}/${book.totalCopies} available',
        ].join(' • '),
        issues: bookHistory(_issues, book.id),
        bookById: _bookById,
        finePerDay: _finePerDay,
        showMember: true,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final active = _issues.where((i) => i.isActive).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final overdue = overdueIssues(_issues);
    final returned = _issues.where((i) => i.isReturned).toList();

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('library')),
          actions: [
            if (_canEditFine)
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Fine setting / جرمانہ ترتیب',
                onPressed: _isLoading ? null : _openFineSettings,
              ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: context.tr('refresh'),
              onPressed: _isLoading ? null : _load,
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: context.tr('library_catalog')),
              Tab(
                text: _canManage
                    ? '${context.tr('library_issued')} (${active.length})'
                    : '${context.tr('library_my_books')} (${active.length})',
              ),
              Tab(text: '${context.tr('library_overdue')} (${overdue.length})'),
              Tab(text: context.tr('library_history')),
            ],
          ),
        ),
        floatingActionButton: _canManage && !_isLoading && _errorMessage == null
            ? FloatingActionButton.extended(
                onPressed: () => _openBookForm(),
                icon: const Icon(Icons.add),
                label: Text(context.tr('library_add_book')),
              )
            : null,
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
                ? AppErrorWidget(message: _errorMessage!, onRetry: _load)
                : TabBarView(
                    children: [
                      _catalogTab(),
                      _issueList(
                        active,
                        emptyText: _canManage
                            ? 'No books issued right now.\nابھی کوئی کتاب جاری نہیں۔'
                            : 'You have no books issued.\nآپ کے پاس کوئی کتاب جاری نہیں۔',
                        showReturn: _canManage,
                      ),
                      _issueList(
                        overdue,
                        emptyText:
                            'No overdue books. Alhamdulillah!\nکوئی کتاب تاخیر سے نہیں۔ الحمد للہ!',
                        showReturn: _canManage,
                      ),
                      _issueList(
                        returned,
                        emptyText:
                            'No returned books yet.\nابھی کوئی واپسی ریکارڈ نہیں۔',
                        showReturn: false,
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _catalogTab() {
    var books = searchBooks(_books, _search);
    if (_category != null) {
      books = books.where((b) => b.category == _category).toList();
    }
    final categories = bookCategories(_books);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            decoration: InputDecoration(
              hintText: context.tr('library_search_hint'),
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
        ),
        if (categories.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                ChoiceChip(
                  label: Text(context.tr('all')),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
                for (final category in categories) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(category),
                    selected: _category == category,
                    onSelected: (selected) =>
                        setState(() => _category = selected ? category : null),
                  ),
                ],
              ],
            ),
          ),
        Expanded(
          child: books.isEmpty
              ? Center(
                  child: Text(
                    _books.isEmpty
                        ? 'No books in the catalog yet.\nکیٹلاگ میں ابھی کوئی کتاب نہیں۔'
                        : 'No book matches your search.\nتلاش سے کوئی کتاب نہیں ملی۔',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                  itemCount: books.length,
                  itemBuilder: (context, index) => _bookTile(books[index]),
                ),
        ),
      ],
    );
  }

  Widget _bookTile(LibraryBookModel book) {
    final available = availableCopies(book, _issues);
    final out = activeIssueCount(book.id, _issues);
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
          child: const Icon(Icons.menu_book, color: AppColors.primary),
        ),
        title: Text(
          book.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          [
            if (book.author != null) book.author!,
            if (book.category != null) book.category!,
            if (book.shelf != null) 'Shelf ${book.shelf}',
            if (book.isbn != null) 'ISBN ${book.isbn}',
          ].join(' • '),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Chip(
              visualDensity: VisualDensity.compact,
              label: Text(
                available > 0
                    ? '$available/${book.totalCopies} ${context.tr('library_available')}'
                    : context.tr('library_not_available'),
              ),
              backgroundColor: available > 0
                  ? Colors.green.withValues(alpha: 0.15)
                  : Colors.red.withValues(alpha: 0.12),
            ),
            if (out > 0)
              Text(
                '$out ${context.tr('library_issued').toLowerCase()}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        onTap: () => _showBookHistory(book),
        onLongPress: _canManage ? () => _bookActions(book) : null,
      ),
    );
  }

  Future<void> _bookActions(LibraryBookModel book) async {
    final available = availableCopies(book, _issues);
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.outbox_outlined),
              title: Text(context.tr('library_issue_book')),
              enabled: available > 0,
              onTap: () => Navigator.pop(sheetContext, 'issue'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(context.tr('edit')),
              onTap: () => Navigator.pop(sheetContext, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(context.tr('library_history')),
              onTap: () => Navigator.pop(sheetContext, 'history'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: Text(context.tr('delete')),
              onTap: () => Navigator.pop(sheetContext, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'issue':
        await _openIssueForm(book: book);
      case 'edit':
        await _openBookForm(book);
      case 'history':
        _showBookHistory(book);
      case 'delete':
        await _deleteBook(book);
    }
  }

  Widget _issueList(
    List<LibraryIssueModel> issues, {
    required String emptyText,
    required bool showReturn,
  }) {
    if (issues.isEmpty) {
      return Center(child: Text(emptyText, textAlign: TextAlign.center));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
      itemCount: issues.length,
      itemBuilder: (context, index) =>
          _issueTile(issues[index], showReturn: showReturn),
    );
  }

  Widget _issueTile(LibraryIssueModel issue, {required bool showReturn}) {
    final book = _bookById[issue.bookId];
    final late = daysOverdue(issue);
    final isLate = issue.isActive && late > 0;
    final fine = projectedFine(issue, finePerDay: _finePerDay);
    return Card(
      child: ListTile(
        leading: Icon(
          issue.memberType == 'teacher' ? Icons.person : Icons.school,
          color: isLate ? Colors.red.shade700 : AppColors.primary,
        ),
        title: Text(
          book?.title ?? 'Book / کتاب',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          [
            issue.memberName,
            '${context.tr('library_due')}: ${libraryDisplayDate(issue.dueDate)}',
            if (isLate) '$late ${context.tr('library_days_late')}',
            if (issue.isReturned)
              '${context.tr('library_returned')}: '
                  '${libraryDisplayDate(issue.returnedAt!)}',
            if (fine > 0)
              '${context.tr('library_fine')}: Rs ${fine.toStringAsFixed(0)}'
                  '${issue.hasUnpaidFine ? ' (${context.tr('library_fine_unpaid')})' : ''}',
          ].join('\n'),
          style: isLate ? TextStyle(color: Colors.red.shade700) : null,
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showReturn && issue.isActive)
              FilledButton.tonal(
                onPressed: () => _returnIssue(issue),
                child: Text(context.tr('library_return')),
              ),
            if (_canManage && issue.hasUnpaidFine)
              IconButton(
                icon: const Icon(Icons.payments_outlined),
                tooltip: context.tr('library_mark_fine_paid'),
                onPressed: () => _run(
                  () => _dataSource.markFinePaid(issue.id),
                  'Fine marked paid / جرمانہ وصول درج ہو گیا',
                ),
              ),
          ],
        ),
        onTap: () => _showMemberHistory(issue),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Book form
// ---------------------------------------------------------------------------

class _BookFormDialog extends StatefulWidget {
  final LibraryBookModel? book;

  const _BookFormDialog({this.book});

  @override
  State<_BookFormDialog> createState() => _BookFormDialogState();
}

class _BookFormDialogState extends State<_BookFormDialog> {
  late final _title = TextEditingController(text: widget.book?.title ?? '');
  late final _author = TextEditingController(text: widget.book?.author ?? '');
  late final _category =
      TextEditingController(text: widget.book?.category ?? '');
  late final _isbn = TextEditingController(text: widget.book?.isbn ?? '');
  late final _shelf = TextEditingController(text: widget.book?.shelf ?? '');
  late final _copies = TextEditingController(
    text: (widget.book?.totalCopies ?? 1).toString(),
  );
  String? _error;

  @override
  void dispose() {
    for (final c in [_title, _author, _category, _isbn, _shelf, _copies]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final copies = int.tryParse(_copies.text.trim()) ?? -1;
    final problem = validateBook(title: _title.text, totalCopies: copies);
    if (problem != null) {
      setState(() => _error = '${problem.urdu}\n${problem.english}');
      return;
    }
    Navigator.pop(
      context,
      LibraryBookModel(
        id: widget.book?.id ?? '',
        title: _title.text.trim(),
        author: _author.text.trim(),
        category: _category.text.trim(),
        isbn: _isbn.text.trim(),
        totalCopies: copies,
        shelf: _shelf.text.trim(),
        createdAt: widget.book?.createdAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.book != null;
    return AlertDialog(
      title: Text(
        isEdit
            ? '${context.tr('edit')} — ${context.tr('library_book')}'
            : context.tr('library_add_book'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: Colors.red.shade700)),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _title,
              decoration: InputDecoration(
                labelText: '${context.tr('library_book_title')} *',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _author,
              decoration: InputDecoration(
                labelText: context.tr('library_author'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _category,
              decoration: InputDecoration(
                labelText: context.tr('library_category'),
                hintText: 'Quran / Hadith / Fiqh / Seerat...',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _copies,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: context.tr('library_total_copies'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _shelf,
                    decoration: InputDecoration(
                      labelText: context.tr('library_shelf'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _isbn,
              decoration: const InputDecoration(
                labelText: 'ISBN',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(context.tr('save')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Issue form
// ---------------------------------------------------------------------------

class _IssueFormDialog extends StatefulWidget {
  final LibraryRemoteDataSource dataSource;
  final List<LibraryBookModel> books;
  final List<LibraryIssueModel> issues;
  final LibraryBookModel? initialBook;
  final String? createdBy;

  const _IssueFormDialog({
    required this.dataSource,
    required this.books,
    required this.issues,
    this.initialBook,
    this.createdBy,
  });

  @override
  State<_IssueFormDialog> createState() => _IssueFormDialogState();
}

class _IssueFormDialogState extends State<_IssueFormDialog> {
  LibraryBookModel? _book;
  String _memberType = 'student';
  LibraryMemberOption? _member;
  List<LibraryMemberOption> _students = [];
  List<LibraryMemberOption> _teachers = [];
  bool _loadingMembers = true;
  String? _error;
  DateTime _dueDate = defaultDueDate(DateTime.now());
  String _memberSearch = '';

  List<LibraryMemberOption> get _members =>
      _memberType == 'teacher' ? _teachers : _students;

  List<LibraryMemberOption> get _visibleMembers {
    final q = _memberSearch.toLowerCase().trim();
    if (q.isEmpty) return _members;
    return _members.where((m) => m.label.toLowerCase().contains(q)).toList();
  }

  @override
  void initState() {
    super.initState();
    _book = widget.initialBook;
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    try {
      final students = await widget.dataSource.listStudentsForPicker();
      final teachers = await widget.dataSource.listTeachersForPicker();
      if (!mounted) return;
      setState(() {
        _students = students;
        _teachers = teachers;
        _loadingMembers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(e, action: 'load members');
        _loadingMembers = false;
      });
    }
  }

  void _save() {
    final book = _book;
    final member = _member;
    if (book == null || member == null) {
      setState(() => _error =
          'کتاب اور رکن دونوں منتخب کریں۔\nSelect both a book and a member.');
      return;
    }
    final check = checkCanIssue(
      book: book,
      issues: widget.issues,
      memberType: member.memberType,
      memberId: member.id,
      issuedAt: DateTime.now(),
      dueDate: _dueDate,
    );
    if (!check.allowed) {
      setState(() => _error = '${check.urduReason}\n${check.englishReason}');
      return;
    }
    Navigator.pop(
      context,
      LibraryIssueModel(
        bookId: book.id,
        memberType: member.memberType,
        memberId: member.id,
        memberName: member.name,
        issuedAt: DateTime.now(),
        dueDate: _dueDate,
        createdBy: widget.createdBy,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final availableBooks = widget.books
        .where((b) => availableCopies(b, widget.issues) > 0)
        .toList();
    return AlertDialog(
      title: Text(context.tr('library_issue_book')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: Colors.red.shade700)),
              const SizedBox(height: 12),
            ],
            DropdownButtonFormField<LibraryBookModel>(
              initialValue: _book,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.tr('library_book'),
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final book in availableBooks)
                  DropdownMenuItem(
                    value: book,
                    child: Text(
                      '${book.title} '
                      '(${availableCopies(book, widget.issues)} '
                      '${context.tr('library_available')})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _book = v),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'student',
                  label: Text(context.tr('student')),
                  icon: const Icon(Icons.school),
                ),
                ButtonSegment(
                  value: 'teacher',
                  label: Text(context.tr('teacher')),
                  icon: const Icon(Icons.person),
                ),
              ],
              selected: {_memberType},
              onSelectionChanged: (selection) => setState(() {
                _memberType = selection.first;
                _member = null;
                _memberSearch = '';
              }),
            ),
            const SizedBox(height: 12),
            if (_loadingMembers)
              const Center(child: CircularProgressIndicator())
            else ...[
              TextField(
                decoration: InputDecoration(
                  hintText: context.tr('search'),
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _memberSearch = v),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: _visibleMembers.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('No member found / کوئی رکن نہیں ملا'),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: _visibleMembers.length,
                        itemBuilder: (context, index) {
                          final member = _visibleMembers[index];
                          final selected = _member?.id == member.id &&
                              _member?.memberType == member.memberType;
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              selected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked,
                              color: selected ? AppColors.primary : null,
                            ),
                            title: Text(member.label),
                            selected: selected,
                            onTap: () => setState(() => _member = member),
                          );
                        },
                      ),
              ),
            ],
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: Text(context.tr('library_due_date')),
              subtitle: Text(libraryDisplayDate(_dueDate)),
              trailing: TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _dueDate,
                    firstDate: libraryDateOnly(DateTime.now()),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null && mounted) {
                    setState(() => _dueDate = picked);
                  }
                },
                child: Text(context.tr('select')),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(
          onPressed: _loadingMembers ? null : _save,
          child: Text(context.tr('library_issue')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// History sheet (member or book)
// ---------------------------------------------------------------------------

class _HistorySheet extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<LibraryIssueModel> issues;
  final Map<String, LibraryBookModel> bookById;
  final double finePerDay;
  final bool showMember;

  const _HistorySheet({
    required this.title,
    required this.subtitle,
    required this.issues,
    required this.bookById,
    required this.finePerDay,
    this.showMember = false,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(subtitle),
            const SizedBox(height: 8),
            Flexible(
              child: issues.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'No loan history yet.\nابھی کوئی اجراء ریکارڈ نہیں۔',
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: issues.length,
                      itemBuilder: (context, index) {
                        final issue = issues[index];
                        final late = daysOverdue(issue);
                        final fine =
                            projectedFine(issue, finePerDay: finePerDay);
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            issue.isActive
                                ? (late > 0
                                    ? Icons.warning_amber
                                    : Icons.outbox_outlined)
                                : Icons.assignment_turned_in_outlined,
                            color: issue.isActive && late > 0
                                ? Colors.red.shade700
                                : null,
                          ),
                          title: Text(
                            showMember
                                ? issue.memberName
                                : (bookById[issue.bookId]?.title ??
                                    'Book / کتاب'),
                          ),
                          subtitle: Text(
                            [
                              '${libraryDisplayDate(issue.issuedAt)} → '
                                  '${libraryDisplayDate(issue.dueDate)}',
                              if (issue.isReturned)
                                '${context.tr('library_returned')}: '
                                    '${libraryDisplayDate(issue.returnedAt!)}',
                              if (issue.isActive && late > 0)
                                '$late ${context.tr('library_days_late')}',
                              if (fine > 0)
                                '${context.tr('library_fine')}: '
                                    'Rs ${fine.toStringAsFixed(0)}'
                                    '${issue.hasUnpaidFine ? ' (${context.tr('library_fine_unpaid')})' : ''}',
                            ].join('\n'),
                          ),
                          isThreeLine: true,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
