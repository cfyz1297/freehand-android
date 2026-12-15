import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

import '../../core/theme.dart';
import '../../core/url_utils.dart';
import '../common/pressable.dart';
import 'markdown_math.dart';

class FreehandMarkdown extends StatelessWidget {
  const FreehandMarkdown(this.data, {super.key, this.selectable = true, this.compact = false, this.hideImageUrl = false});
  final String data;
  final bool selectable;
  final bool compact;
  final bool hideImageUrl;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final dark = context.isDark;
    final body = context.text.bodyLarge?.copyWith(fontSize: compact ? 14 : 15.5, height: 1.62);
    return MarkdownBody(
      data: data,
      selectable: selectable,
      softLineBreak: true,
      imageBuilder: (uri, title, alt) => _SafeMarkdownImage(uri: uri, alt: alt, hideUrl: hideImageUrl),
      builders: {
        'math': MathElementBuilder(),
        'mathblock': MathElementBuilder(block: true),
      },
      extensionSet: md.ExtensionSet(
        [...md.ExtensionSet.gitHubFlavored.blockSyntaxes, const MathBlockSyntax()],
        [...md.ExtensionSet.gitHubFlavored.inlineSyntaxes, MathInlineSyntax(), LatexParenSyntax()],
      ),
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

/// Never auto-fetches model-supplied image URLs; the user opens them explicitly.
class _SafeMarkdownImage extends StatelessWidget {
  const _SafeMarkdownImage({required this.uri, required this.alt, this.hideUrl = false});
  final Uri uri;
  final String? alt;
  final bool hideUrl;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final raw = uri.toString();
    final target = externalHttpUri(raw);
    final altText = (alt ?? '').trim();
    final label = altText.isNotEmpty ? altText : (hideUrl ? 'image' : raw);
    final tile = Container(
      constraints: const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(10), border: Border.all(color: p.hairline)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(target == null ? Icons.image_not_supported_outlined : Icons.image_outlined, size: 16, color: p.muted),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              target == null ? 'Blocked image · $label' : 'Open image · $label',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall?.copyWith(color: p.muted, fontSize: 11),
            ),
          ),
        ],
      ),
    );
    if (target == null) return tile;
    return Pressable(onTap: () => openExternalUrl(raw), child: tile);
  }
}
