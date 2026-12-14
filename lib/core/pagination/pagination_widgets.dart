import 'package:flutter/material.dart';

/// "Load more" footer for server-paginated lists (Phase 7).
///
/// Shows a bilingual button while more pages exist, a spinner while the
/// next page is loading, and an honest "showing X of Y" line. When
/// [totalCount] is unknown only the loaded count is shown.
class LoadMoreFooter extends StatelessWidget {
  final bool hasMore;
  final bool isLoadingMore;
  final int loadedCount;
  final int? totalCount;
  final VoidCallback? onLoadMore;

  const LoadMoreFooter({
    super.key,
    required this.hasMore,
    required this.isLoadingMore,
    required this.loadedCount,
    this.totalCount,
    this.onLoadMore,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final countText = totalCount == null
        ? 'Showing $loadedCount / $loadedCount دکھائے جا رہے ہیں'
        : 'Showing $loadedCount of $totalCount / '
            'کل $totalCount میں سے $loadedCount دکھائے جا رہے ہیں';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            countText,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          if (isLoadingMore)
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          else if (hasMore)
            OutlinedButton.icon(
              onPressed: onLoadMore,
              icon: const Icon(Icons.expand_more_rounded),
              label: const Text('Load more / مزید دکھائیں'),
            )
          else if (loadedCount > 0)
            Text(
              'All records loaded / تمام ریکارڈ دکھا دیے گئے ہیں',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: Colors.grey.shade600),
            ),
        ],
      ),
    );
  }
}
