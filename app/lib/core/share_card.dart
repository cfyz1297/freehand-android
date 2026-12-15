import 'diagnostics.dart';

const String _shareMask = '[redacted]';

const int maxShareCardChars = 4000;
const int maxShareCardLines = 80;

const Map<String, String> _htmlEntities = {
  'amp': '&',
  'AMP': '&',
  'lt': '<',
  'LT': '<',
  'gt': '>',
  'GT': '>',
  'quot': '"',
  'QUOT': '"',
  'apos': "'",
  'sol': '/',
  'colon': ':',
  'comma': ',',
  'period': '.',
  'semi': ';',
  'num': '#',
  'excl': '!',
  'quest': '?',
  'percnt': '%',
  'plus': '+',
  'equals': '=',
  'ast': '*',
  'midast': '*',
  'commat': '@',
  'lowbar': '_',
  'UnderBar': '_',
  'grave': '`',
  'DiacriticalGrave': '`',
  'lpar': '(',
  'rpar': ')',
  'lsqb': '[',
  'rsqb': ']',
  'lbrack': '[',
  'rbrack': ']',
  'lcub': '{',
  'rcub': '}',
  'lbrace': '{',
  'rbrace': '}',
  'verbar': '|',
  'vert': '|',
  'VerticalLine': '|',
};

final RegExp _shareInvisible = RegExp(r'[\p{M}\p{Cf}\x00-\x08\x0B\x0C\x0E-\x1F\x7F\x80-\x9F]', unicode: true);

String _stripShareInvisible(String input) => input.replaceAll(_shareInvisible, '');

String _decodeShareEntities(String input) {
  return input.replaceAllMapped(
    RegExp(r'&(?:#([0-9]{1,7})|#[xX]([a-fA-F0-9]{1,6})|([A-Za-z][A-Za-z0-9]{1,31}));'),
    (match) {
      final decimal = match[1];
      final hex = match[2];
      if (decimal != null || hex != null) {
        final value = decimal != null ? int.tryParse(decimal) : int.tryParse(hex!, radix: 16);
        if (value != null && value > 0 && value <= 0x10FFFF) return String.fromCharCode(value);
        return match.group(0)!;
      }
      return _htmlEntities[match[3]] ?? match.group(0)!;
    },
  );
}

/// Rough rendered text: enough to spot a secret split by Markdown emphasis,
/// escapes, entities or code markers before the card renders the Markdown.
String _normalizeMarkdownForShare(String input) {
  var text = _decodeShareEntities(input);
  text = text.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
  text = text.replaceAll(RegExp(r'<\?[\s\S]*?\?>'), '');
  text = text.replaceAll(RegExp(r'<!\[CDATA\[[\s\S]*?\]\]>'), '');
  text = text.replaceAll(RegExp(r'<![^>]*>'), '');
  text = text.replaceAllMapped(RegExp(r'!?\[([^\]]*)\]\([^)]*\)'), (match) => match[1] ?? '');
  text = text.replaceAllMapped(RegExp(r'!?\[([^\]]*)\]\[[^\]]*\]'), (match) => match[1] ?? '');
  text = text.replaceAll(RegExp(r'</?[A-Za-z][A-Za-z0-9-]*(?:\s[^<>]*)?/?>'), '');
  // Math delimiters and Markdown escapes can split a key without appearing in
  // the rendered text; remove them before the second redaction pass.
  text = text.replaceAll(RegExp(r'\\[()\[\]]'), '');
  text = text.replaceAll(r'$', '');
  text = text.replaceAll(RegExp(r'\\[A-Za-z]+'), '');
  text = text.replaceAllMapped(RegExp(r'\\([^\w\s])'), (match) => match[1]!);
  text = text.replaceAll(RegExp(r'[*~`]'), '');
  text = text.replaceAll(RegExp(r'[\[\](){}]'), '');
  text = _stripShareInvisible(text);
  return text;
}

String _redactSharePaths(String text) {
  var out = text.replaceAllMapped(
    RegExp(r'''(?<!\w)/(?:data/(?:user|data)/[A-Za-z0-9._-]+|data/local/tmp|home/[A-Za-z0-9._-]+|root|tmp|opt|var|proc|sdcard|storage/emulated/0|Users/[A-Za-z0-9._-]+|etc|usr|lib|lib64|srv|media|sys|boot|mnt|run|dev|bin)(?:/[^\s`"'<>)]*)?'''),
    (_) => '~',
  );
  out = out.replaceAllMapped(RegExp(r'''(?<!\w)~[/\\][^\s`"'<>)]*'''), (_) => '~');
  out = out.replaceAllMapped(RegExp(r'''(?<![A-Za-z])[A-Za-z]:[\\/][^\s`"'<>)]*'''), (_) => '~');
  return out;
}

String _redactShareUrl(String url) {
  return url
      .replaceAllMapped(RegExp(r'\?[^#]*'), (_) => '?$_shareMask')
      .replaceAllMapped(RegExp(r'#.*$'), (_) => '#$_shareMask');
}

/// Best-effort redaction for text drawn into an image that leaves the phone.
int _urlEnd(String text, int start) {
  var depth = 0;
  var i = start;
  while (i < text.length) {
    final c = text.codeUnitAt(i);
    if (c <= 0x20 || c == 0x3C || c == 0x3E) break;
    if (c == 0x28) {
      depth++;
    } else if (c == 0x29) {
      if (depth == 0) break;
      depth--;
    }
    i++;
  }
  return i;
}

String redactShareText(String input) {
  final text = redactDiagnostics(_stripShareInvisible(input), mask: _shareMask);
  final starts = RegExp(r'https?://', caseSensitive: false).allMatches(text);
  final out = StringBuffer();
  var last = 0;
  for (final match in starts) {
    if (match.start < last) continue;
    final end = _urlEnd(text, match.end);
    out.write(_redactSharePaths(text.substring(last, match.start)));
    out.write(_redactShareUrl(text.substring(match.start, end)));
    last = end;
  }
  out.write(_redactSharePaths(text.substring(last)));
  return out.toString();
}

/// Keeps a card a safe image size while preserving whole Unicode characters.
String clampShareCardText(
  String input, {
  int maxChars = maxShareCardChars,
  int maxLines = maxShareCardLines,
}) {
  if (maxChars <= 0 || maxLines <= 0) return '';
  var text = input;
  var truncated = false;
  final runes = text.runes;
  if (runes.length > maxChars) {
    text = String.fromCharCodes(runes.take(maxChars));
    truncated = true;
  }
  final lines = text.split('\n');
  if (lines.length > maxLines) {
    text = lines.take(maxLines).join('\n');
    truncated = true;
  }
  return truncated ? '$text…' : text;
}

class ShareCardContent {
  const ShareCardContent({
    this.title = '',
    this.question = '',
    required this.answer,
    this.model = '',
    this.at,
    this.plainAnswer = false,
  });

  factory ShareCardContent.fromConversation({
    String title = '',
    String question = '',
    required String answer,
    String model = '',
    DateTime? at,
  }) {
    final redactedAnswer = redactShareText(answer).trim();
    final normalized = _normalizeMarkdownForShare(redactedAnswer);
    final normalizedRedacted = redactShareText(normalized);
    final unsafeAfterNormalization = normalizedRedacted != normalized;
    final baseAnswer = unsafeAfterNormalization ? normalizedRedacted : redactedAnswer;
    final answerText = clampShareCardText(baseAnswer);
    return ShareCardContent(
      title: clampShareCardText(redactShareText(title).trim(), maxChars: 200, maxLines: 2),
      question: clampShareCardText(redactShareText(question).trim(), maxChars: 1000, maxLines: 10),
      answer: answerText,
      model: clampShareCardText(redactShareText(model).trim(), maxChars: 100, maxLines: 1),
      at: at,
      plainAnswer: unsafeAfterNormalization || answerText != baseAnswer,
    );
  }

  final String title;
  final String question;
  final String answer;
  final String model;
  final DateTime? at;

  /// True when the answer is clamped or was normalized to hide an obfuscated
  /// secret; the card then renders plain text instead of Markdown/math.
  final bool plainAnswer;
}
