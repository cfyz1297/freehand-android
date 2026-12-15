import 'package:flutter/material.dart';

import '../../core/theme.dart';

final Map<String, GlobalKey> _settingsAnchorKeys = {};

GlobalKey settingsAnchorKey(String id) => _settingsAnchorKeys.putIfAbsent(id, GlobalKey.new);

class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, required this.title, required this.children, this.footer});
  final String title;
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(title.toUpperCase(), style: context.text.labelSmall?.copyWith(color: p.faint, letterSpacing: 0.8, fontSize: 9.5)),
          ),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: p.hairline, width: 0.7),
            ),
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  children[i],
                  if (i != children.length - 1) Divider(color: p.hairline, height: 1, indent: 52),
                ],
              ],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(footer!, style: context.text.labelSmall?.copyWith(color: p.faint, height: 1.5)),
            ),
        ],
      ),
    );
  }
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({super.key, this.id, required this.icon, required this.title, this.subtitle, this.value, this.onTap, this.danger = false, this.trailing});
  final String? id;
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final VoidCallback? onTap;
  final bool danger;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final child = InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
        child: Row(
          children: [
            Icon(icon, size: 19, color: danger ? p.danger : p.muted),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.bodyMedium?.copyWith(color: danger ? p.danger : p.ink, fontWeight: FontWeight.w600)),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitle!, style: context.text.labelSmall?.copyWith(color: p.faint, height: 1.4)),
                    ),
                ],
              ),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(value!, style: context.text.labelMedium?.copyWith(color: p.muted, fontSize: 11.5)),
              ),
            if (trailing != null) trailing!,
            if (onTap != null) ...[
              const SizedBox(width: 5),
              Icon(Icons.chevron_right_rounded, size: 17, color: p.faint),
            ],
          ],
        ),
      ),
    );
    return id == null ? child : KeyedSubtree(key: settingsAnchorKey(id!), child: child);
  }
}
