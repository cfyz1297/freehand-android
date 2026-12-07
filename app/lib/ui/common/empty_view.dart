import 'package:flutter/material.dart';

import '../../core/theme.dart';

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(18)),
              child: Icon(icon, size: 23, color: p.faint),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: context.text.headlineSmall),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
