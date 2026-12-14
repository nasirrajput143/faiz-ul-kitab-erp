import 'package:flutter/material.dart';

import 'package:faiz_ul_kitab/core/cache/offline_cache.dart';

/// Banner shown when a screen is displaying cached (offline) data.
///
/// Honest wording: the data may be old, and saving changes still needs
/// internet — nothing is queued for later sync.
class OfflineBanner extends StatelessWidget {
  /// When the cached copy was saved; null hides the age line.
  final DateTime? savedAt;
  final VoidCallback? onRetry;

  const OfflineBanner({super.key, this.savedAt, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cloud_off_rounded, size: 20, color: Colors.amber.shade900),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'آف لائن: محفوظ شدہ پرانا ڈیٹا دکھایا جا رہا ہے۔ '
                  'نئی تبدیلیاں محفوظ کرنے کے لیے انٹرنیٹ ضروری ہے۔',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.amber.shade900,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Offline: showing the last saved copy. '
                  'Saving changes still needs internet.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.amber.shade900),
                ),
                if (savedAt != null)
                  Text(
                    'آخری تازہ کاری: ${formatCacheAge(savedAt!)} '
                    '/ Last updated ${formatCacheAge(savedAt!)}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: Colors.amber.shade900),
                  ),
              ],
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text('Retry / دوبارہ'),
            ),
        ],
      ),
    );
  }
}

/// Small "last updated …" label for screens that have fresh or cached
/// data. Pass [isOffline] true when the data came from the cache.
class LastUpdatedLabel extends StatelessWidget {
  final DateTime savedAt;
  final bool isOffline;

  const LastUpdatedLabel({
    super.key,
    required this.savedAt,
    this.isOffline = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isOffline ? Icons.cloud_off_rounded : Icons.cloud_done_rounded,
          size: 14,
          color: Colors.grey.shade600,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            'آخری تازہ کاری: ${formatCacheAge(savedAt)} '
            '/ Last updated ${formatCacheAge(savedAt)}',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: Colors.grey.shade600),
          ),
        ),
      ],
    );
  }
}
