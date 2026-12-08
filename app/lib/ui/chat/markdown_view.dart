import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../../core/theme.dart';

class FreehandMarkdown extends StatelessWidget {
  const FreehandMarkdown(this.data, {super.key, this.selectable = true, this.compact = false});
  final String data;
  final bool selectable;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final dark = context.isDark;
    final body = context.text.bodyLarge?.copyWith(fontSize: compact ? 14 : 15.5, height: 1.62);
    return MarkdownBody(
      data: data,
      selectable: selectable,
      softLineBreak: true,
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: body,
        pPadding: const EdgeInsets.only(bottom: 10),
        h1: context.text.headlineLarge,
        h1Padding: const EdgeInsets.only(top: 12, bottom: 6),
        h2: context.text.headlineMedium,
        h2Padding: const EdgeInsets.only(top: 12, bottom: 4),
        h3: context.text.titleLarge,
        h3Padding: const EdgeInsets.only(top: 10, bottom: 4),
        strong: body?.copyWith(fontWeight: FontWeight.w700),
        em: body?.copyWith(fontStyle: FontStyle.italic),
        a: body?.copyWith(color: p.blue, decoration: TextDecoration.underline, decorationColor: p.blue.withOpacity(0.4)),
        blockquote: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.6),
        blockquoteDecoration: BoxDecoration(
          border: Border(left: BorderSide(color: p.accent.withOpacity(0.55), width: 2.5)),
          color: p.surfaceAlt.withOpacity(0.6),
        ),
        blockquotePadding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        code: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12.5, height: 1.5, color: p.ink, backgroundColor: p.codeBg),
        codeblockDecoration: BoxDecoration(color: dark ? const Color(0xFF151517) : const Color(0xFFF4F1EA), borderRadius: BorderRadius.circular(14)),
        codeblockPadding: const EdgeInsets.all(14),
        listBullet: body,
        listIndent: 22,
        horizontalRuleDecoration: BoxDecoration(border: Border(top: BorderSide(color: p.hairline))),
        tableHead: body?.copyWith(fontWeight: FontWeight.w700),
        tableBody: body,
        tableBorder: TableBorder.all(color: p.hairline, width: 0.7),
        tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        blockSpacing: 8,
      ),
    );
  }
}
