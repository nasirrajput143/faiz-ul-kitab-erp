import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/push/push_service.dart';

/// Settings tile showing the push-notification state (Phase 7f).
///
/// The coordinator drops this into the Settings page; it reads the
/// shared [PushService.instance] unless a service is passed (tests).
/// Urdu first, English second, matching the rest of the app.
class PushStatusWidget extends StatelessWidget {
  final PushService? service;

  const PushStatusWidget({super.key, this.service});

  @override
  Widget build(BuildContext context) {
    final push = service ?? PushService.instance;
    return ValueListenableBuilder<PushStatus>(
      valueListenable: push.statusNotifier,
      builder: (context, status, _) {
        final (icon, urduTitle, englishDetail) = switch (status) {
          PushStatus.notConfigured => (
              Icons.notifications_off_outlined,
              'پش اطلاعات ابھی ترتیب نہیں دی گئیں',
              'Push notifications are not set up yet. '
                  'See docs/PUSH_SETUP.md to connect Firebase '
                  '(free) and rebuild with PUSH_ENABLED=true.',
            ),
          PushStatus.configured => (
              Icons.notifications_active_outlined,
              'پش اطلاعات فعال ہیں',
              'Push notifications are enabled on this device.',
            ),
          PushStatus.error => (
              Icons.notifications_off_outlined,
              'پش اطلاعات شروع نہیں ہو سکیں',
              'Push notifications could not start. Check '
                  'google-services.json and docs/PUSH_SETUP.md.'
                  '${push.lastError == null ? '' : '\n${push.lastError}'}',
            ),
        };
        return ListTile(
          leading: Icon(icon),
          title: Text(urduTitle),
          subtitle: Text(englishDetail),
          isThreeLine: status != PushStatus.configured,
        );
      },
    );
  }
}

/// Shows a foreground push message as an in-app banner.
///
/// Foreground messages are NOT displayed by Android automatically,
/// and this app deliberately has no flutter_local_notifications
/// dependency, so the app shell listens to
/// [PushService.foregroundMessages] and calls this. Example wiring
/// (coordinator, in the app shell):
///
/// ```dart
/// PushService.instance.foregroundMessages.listen((message) {
///   if (mounted) showPushForegroundBanner(context, message);
/// });
/// ```
void showPushForegroundBanner(
  BuildContext context,
  PushNotificationMessage message,
) {
  final title = message.title.trim();
  final body = message.body.trim();
  if (title.isEmpty && body.isEmpty) return;
  ScaffoldMessenger.of(context).showMaterialBanner(
    MaterialBanner(
      leading: const Icon(Icons.notifications_active_outlined),
      content: Text(
        [title, body].where((part) => part.isNotEmpty).join('\n'),
      ),
      actions: [
        TextButton(
          onPressed: () =>
              ScaffoldMessenger.of(context).hideCurrentMaterialBanner(),
          child: const Text('ٹھیک ہے / OK'),
        ),
      ],
    ),
  );
}
