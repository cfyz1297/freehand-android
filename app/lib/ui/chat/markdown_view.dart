import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:flutter_highlight/themes/atom-one-light.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;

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
      builders: {
        'pre': _CodeBlockBuilder(dark: dark, palette: p),
      },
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

class _CodeBlockBuilder extends MarkdownElementBuilder {
  _CodeBlockBuilder({required this.dark, required this.palette});
  final bool dark;
  final AppPalette palette;

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final codeElement = element.children?.isNotEmpty == true ? element.children!.first : null;
    final code = codeElement is md.Element ? codeElement.textContent : element.textContent;
    final className = codeElement is md.Element ? codeElement.attributes['class'] ?? '' : '';
    var language = className.startsWith('language-') ? className.substring(9) : '';
    if (language.isEmpty) language = 'plaintext';
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: dark ? const Color(0xFF151517) : const Color(0xFFF4F1EA),
        border: Border.all(color: palette.hairline, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 0),
            child: Row(
              children: [
                Text(language == 'plaintext' ? 'code' : language,
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, letterSpacing: 0.3, fontWeight: FontWeight.w700, color: palette.faint)),
                const Spacer(),
                IconButton(
                  tooltip: 'Copy',
                  visualDensity: VisualDensity.compact,
                  iconSize: 15,
                  color: palette.muted,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: code));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied')));
                  },
                  icon: const Icon(Icons.copy_rounded),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
            child: HighlightView(
              code.trimRight(),
              language: _known(language),
              theme: dark ? atomOneDarkTheme : atomOneLightTheme,
              padding: EdgeInsets.zero,
              textStyle: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12.5, height: 1.55),
            ),
          ),
        ],
      ),
    );
  }

  String _known(String language) {
    const known = {
      'bash', 'sh', 'shell', 'zsh', 'dart', 'python', 'py', 'javascript', 'js', 'typescript', 'ts', 'json',
      'yaml', 'yml', 'xml', 'html', 'css', 'sql', 'kotlin', 'java', 'swift', 'go', 'rust', 'diff', 'markdown',
      'ini', 'dockerfile', 'makefile', 'c', 'cpp', 'csharp', 'php', 'ruby', 'lua', 'plaintext', 'text',
    };
    if (known.contains(language.toLowerCase())) {
      if (language == 'py') return 'python';
      if (language == 'js') return 'javascript';
      if (language == 'ts') return 'typescript';
      if (language == 'yml') return 'yaml';
      if (language == 'sh' || language == 'shell' || language == 'zsh') return 'bash';
      return language.toLowerCase();
    }
    return 'plaintext';
  }
}
