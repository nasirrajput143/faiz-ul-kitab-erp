import 'package:flutter/material.dart';

class ReleaseTileWidget extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isPassed;

  const ReleaseTileWidget({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isPassed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = isPassed ? Colors.green.shade800 : Colors.orange.shade800;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: statusColor.withAlpha(50)),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: statusColor.withAlpha(20),
          child: Icon(icon, color: statusColor, size: 20),
        ),
        title: Text(
          title,
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: statusColor.withAlpha(20),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            isPassed ? 'VERIFIED' : 'PENDING',
            style: theme.textTheme.bodySmall?.copyWith(
              color: statusColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
