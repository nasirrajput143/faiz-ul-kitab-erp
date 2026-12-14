/// Server-side pagination helpers (Phase 7).
///
/// Pure Dart (no Flutter, no Supabase) so the range math is unit-testable.
/// Pages translate a [PageRequest] into a PostgREST `.range(from, to)`
/// call and use [hasMoreAfterPage] / [PageResult.hasMore] to decide
/// whether a "load more" affordance should stay visible.
///
/// Coordinator note: attendance history and the audit log can reuse
/// [PageRequest] + [LoadMoreFooter] (pagination_widgets.dart) the same
/// way the student / fee-voucher / expense lists do — those screens are
/// owned by other Phase 7 workstreams, so they are not wired here.
library;

/// Default number of rows fetched per page in list screens.
const int kDefaultPageSize = 50;

/// One page of a server-side list query. Pages are 0-based: page 0 is
/// the first [pageSize] rows.
class PageRequest {
  final int page;
  final int pageSize;

  const PageRequest({this.page = 0, this.pageSize = kDefaultPageSize})
      : assert(page >= 0, 'page must not be negative'),
        assert(pageSize > 0, 'pageSize must be positive');

  /// First row index (inclusive) for PostgREST `.range(from, to)`.
  int get from => page * pageSize;

  /// Last row index (inclusive) for PostgREST `.range(from, to)`.
  int get to => from + pageSize - 1;

  bool get isFirstPage => page == 0;

  PageRequest next() => PageRequest(page: page + 1, pageSize: pageSize);

  PageRequest first() => PageRequest(page: 0, pageSize: pageSize);

  @override
  bool operator ==(Object other) =>
      other is PageRequest && other.page == page && other.pageSize == pageSize;

  @override
  int get hashCode => Object.hash(page, pageSize);

  @override
  String toString() => 'PageRequest(page: $page, pageSize: $pageSize, '
      'range: $from-$to)';
}

/// Whether another page may exist after a fetch.
///
/// When the server reported a [totalCount] (PostgREST exact count) the
/// answer is exact: more rows exist while fewer than [totalCount] rows
/// have been loaded. Without a total, a full page ([fetchedCount] ==
/// [PageRequest.pageSize]) suggests there may be more; a short page is
/// definitely the last one. The full-page heuristic can offer one extra
/// "load more" that returns zero rows when the total is an exact
/// multiple of the page size — harmless, and [PageResult] then reports
/// `hasMore == false`.
bool hasMoreAfterPage({
  required PageRequest request,
  required int fetchedCount,
  required int loadedCount,
  int? totalCount,
}) {
  if (totalCount != null) return loadedCount < totalCount;
  return fetchedCount >= request.pageSize;
}

/// The outcome of fetching one [PageRequest].
class PageResult<T> {
  final List<T> items;
  final PageRequest request;

  /// Exact total number of matching rows, when the server reported one
  /// (`.count(CountOption.exact)`); null when unknown.
  final int? totalCount;

  /// Rows loaded so far including this page. For a first-page fetch this
  /// equals `items.length`; for load-more fetches the caller passes the
  /// running total so [hasMore] stays exact.
  final int loadedCount;

  const PageResult({
    required this.items,
    required this.request,
    this.totalCount,
    int? loadedCount,
  }) : loadedCount = loadedCount ?? items.length;

  bool get hasMore => hasMoreAfterPage(
        request: request,
        fetchedCount: items.length,
        loadedCount: loadedCount,
        totalCount: totalCount,
      );

  /// The request for the following page, or null when [hasMore] is false.
  PageRequest? get nextRequest => hasMore ? request.next() : null;
}

/// Escapes a user-typed search term for a PostgREST `ilike` pattern used
/// inside an `.or(...)` filter: LIKE wildcards (`%`, `_`, `\`) and the
/// `or` syntax characters (`,`, `(`, `)`, `*`) are removed so a typed
/// comma or bracket cannot break — or widen — the filter. Returns an
/// empty string when nothing searchable remains.
String sanitizeSearchTerm(String raw) {
  return raw
      .replaceAll(RegExp(r'[%_\\,()*]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Builds a PostgREST `.or(...)` condition matching [term] (already
/// sanitized, non-empty) against any of [columns] with `ilike`.
/// Example: `orIlikeCondition(['full_name', 'roll_number'], 'ali')` →
/// `full_name.ilike.%ali%,roll_number.ilike.%ali%`.
String orIlikeCondition(List<String> columns, String term) {
  return columns.map((c) => '$c.ilike.%$term%').join(',');
}
