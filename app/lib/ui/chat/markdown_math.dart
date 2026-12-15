import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:markdown/markdown.dart' as md;

const int _maxInlineMath = 2000;
const int _maxBlockMath = 4000;

/// Macro definitions can expand recursively into huge token trees before the
/// package's expansion limit fires, freezing the UI; render them as text.
final RegExp _macroDefinition = RegExp(
  r'\\(?:newcommand|renewcommand|providecommand|def|edef|gdef|xdef|let|futurelet|csname)\b',
);

bool _validMath(String source, int limit) =>
    source.isNotEmpty && source.length <= limit && !_macroDefinition.hasMatch(source);

final RegExp _leadingDigit = RegExp(r'^\d');
final RegExp _digit = RegExp(r'\d');
final RegExp _rangeEnd = RegExp(r'[-–—−,;:/+]$');

/// `$5-$10`, `$5,$10` etc. must stay currency, not become math `5-`.
bool _isCurrencyRange(String source, String markdown, int matchEnd) =>
    _leadingDigit.hasMatch(source) &&
    _rangeEnd.hasMatch(source) &&
    matchEnd < markdown.length &&
    _digit.hasMatch(markdown[matchEnd]);

/// Inline `$...$` and `$$...$$`; surrounding whitespace keeps currency text.
class MathInlineSyntax extends md.InlineSyntax {
  MathInlineSyntax()
      : super(
          r'\$\$(?!\s)((?:\\.|[^\\\n`]){1,4000}?)(?<!\s)\$\$|\$(?!\$|\s)((?:\\.|[^$\\\n`]){1,2000}?)(?<!\s)\$',
          startCharacter: 0x24,
        );

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final display = match.group(1) != null;
    final source = (display ? match.group(1) : match.group(2))?.trim() ?? '';
    final limit = display ? _maxBlockMath : _maxInlineMath;
    if (!display && _isCurrencyRange(source, parser.source, match.end)) {
      parser.addNode(md.Text(match.group(0)!));
      return true;
    }
    if (!_validMath(source, limit)) {
      parser.addNode(md.Text(match.group(0)!));
      return true;
    }
    parser.addNode(md.Element.text('math', source, {'display': display ? 'true' : 'false'}));
    return true;
  }
}

/// LaTeX delimiters `\[...\]` (display) and `\(...\)` (inline).
class LatexParenSyntax extends md.InlineSyntax {
  LatexParenSyntax()
      : super(
          r'\\\[((?:\\.|[^\\\n`]){1,4000}?)\\\]|\\\(((?:\\.|[^\\\n`]){1,2000}?)\\\)',
          startCharacter: 0x5c,
        );

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final display = match.group(1) != null;
    final source = (display ? match.group(1) : match.group(2))?.trim() ?? '';
    final limit = display ? _maxBlockMath : _maxInlineMath;
    if (!_validMath(source, limit)) {
      parser.addNode(md.Text(match.group(0)!));
      return true;
    }
    parser.addNode(md.Element.text('math', source, {'display': display ? 'true' : 'false'}));
    return true;
  }
}

/// A `$$`/`\[` block on its own lines; unclosed blocks fall back to text.
class MathBlockSyntax extends md.BlockSyntax {
  const MathBlockSyntax();

  static final _singleDollar = RegExp(r'^ {0,3}\$\$(.+?)\$\$\s*$');
  static final _singleBracket = RegExp(r'^ {0,3}\\\[(.+?)\\\]\s*$');
  static final _startDollar = RegExp(r'^ {0,3}\$\$(.*)$');
  static final _startBracket = RegExp(r'^ {0,3}\\\[(.*)$');
  static final _endDollar = RegExp(r'^(.*)\$\$\s*$');
  static final _endBracket = RegExp(r'^(.*)\\\]\s*$');

  @override
  RegExp get pattern => _startDollar;

  @override
  bool canParse(md.BlockParser parser) {
    final line = parser.current.content;
    return _singleDollar.hasMatch(line) ||
        _singleBracket.hasMatch(line) ||
        _startDollar.hasMatch(line) ||
        _startBracket.hasMatch(line);
  }

  @override
  md.Node? parse(md.BlockParser parser) {
    final line = parser.current.content;
    for (final single in [_singleDollar, _singleBracket]) {
      final match = single.firstMatch(line);
      if (match != null) {
        final source = match.group(1)!.trim();
        if (!_validMath(source, _maxBlockMath)) return null;
        parser.advance();
        return _node(source);
      }
    }

    final dollarStart = _startDollar.firstMatch(line);
    final bracketStart = dollarStart == null ? _startBracket.firstMatch(line) : null;
    if (dollarStart == null && bracketStart == null) return null;
    final dollar = dollarStart != null;
    final remainder = (dollarStart?.group(1) ?? bracketStart!.group(1))!;
    if (remainder.contains(dollar ? r'$$' : r'\]')) return null;

    final endPattern = dollar ? _endDollar : _endBracket;
    var offset = 1;
    RegExpMatch? closeMatch;
    while (true) {
      final next = parser.peek(offset);
      if (next == null) return null;
      closeMatch = endPattern.firstMatch(next.content);
      if (closeMatch != null) break;
      offset++;
    }

    final lines = <String>[];
    final opener = remainder.trim();
    if (opener.isNotEmpty) lines.add(opener);
    for (var i = 1; i < offset; i++) {
      lines.add(parser.peek(i)!.content);
    }
    final closer = closeMatch.group(1)!.trim();
    if (closer.isNotEmpty) lines.add(closer);
    final source = lines.join('\n').trim();
    if (!_validMath(source, _maxBlockMath)) return null;
    for (var i = 0; i <= offset; i++) {
      parser.advance();
    }
    return _node(source);
  }

  md.Node _node(String source) => md.Element.empty('mathblock', {'source': source});
}
class MathElementBuilder extends MarkdownElementBuilder {
  MathElementBuilder({this.block = false});

  final bool block;

  @override
  bool isBlockElement() => block;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final source = (element.attributes['source'] ?? element.textContent).trim();
    final base = parentStyle ?? preferredStyle ?? DefaultTextStyle.of(context).style;
    final style = base.copyWith(color: base.color ?? Theme.of(context).colorScheme.onSurface);
    final display = block || element.attributes['display'] == 'true';
    final limit = display ? _maxBlockMath : _maxInlineMath;
    if (!_validMath(source, limit)) {
      final fallback = Text(
        source,
        style: style.copyWith(fontFamily: 'JetBrainsMono', fontSize: (style.fontSize ?? 15.5) * 0.85),
      );
      if (block) return fallback;
      return Text.rich(TextSpan(children: [WidgetSpan(alignment: PlaceholderAlignment.middle, child: fallback)]));
    }
    final math = Math.tex(
      source,
      mathStyle: display ? MathStyle.display : MathStyle.text,
      textStyle: style.copyWith(fontSize: block ? (style.fontSize ?? 15.5) * 1.08 : style.fontSize),
      settings: const TexParserSettings(maxExpand: 200),
      onErrorFallback: (error) => Text(
        source,
        style: style.copyWith(fontFamily: 'JetBrainsMono', fontSize: (style.fontSize ?? 15.5) * 0.85),
      ),
    );
    if (block) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: math),
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: FittedBox(fit: BoxFit.scaleDown, child: math),
          ),
        ],
      ),
    );
  }
}
