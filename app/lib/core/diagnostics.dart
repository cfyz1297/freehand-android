import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../data/models.dart';

enum DiagnosticSeverity { info, warning, error }

class DiagnosticFinding {
  const DiagnosticFinding({
    required this.code,
    required this.title,
    required this.detail,
    required this.severity,
  });

  final String code;
  final String title;
  final String detail;
  final DiagnosticSeverity severity;
}

/// Finds known failure patterns in the runtime state and engine log.
List<DiagnosticFinding> analyzeDiagnostics({
  required RuntimeStatus runtime,
  required String engineLog,
}) {
  final findings = <DiagnosticFinding>[];
  final log = engineLog.toLowerCase();
  final known = <String>{};
  void add(DiagnosticFinding finding) {
    if (known.add(finding.code)) findings.add(finding);
  }

  if (runtime.failed || (runtime.error ?? '').isNotEmpty) {
    add(DiagnosticFinding(
      code: 'runtime_error',
      title: 'The local engine reported an error',
      detail: redactDiagnostics((runtime.error ?? 'The engine entered an error state.').trim()).split('\n').take(4).join(' '),
      severity: DiagnosticSeverity.error,
    ));
  }
  if (log.contains('not enough free space')) {
    add(const DiagnosticFinding(
      code: 'storage',
      title: 'Not enough free storage',
      detail: 'Free space on the phone, then try installing the runtime again.',
      severity: DiagnosticSeverity.error,
    ));
  }
  if (log.contains('could not remove all local files')) {
    add(const DiagnosticFinding(
      code: 'cleanup',
      title: 'Some local runtime files could not be removed',
      detail: 'Close the app completely and try Reset Linux runtime again.',
      severity: DiagnosticSeverity.error,
    ));
  }
  if (log.contains('did not start in time')) {
    add(const DiagnosticFinding(
      code: 'startup',
      title: 'The engine did not announce its address in time',
      detail: 'The first start can be slow. Try again and inspect the engine log if it repeats.',
      severity: DiagnosticSeverity.warning,
    ));
  }
  if (RegExp(r'certificate_verify_failed|certificate verify|ssl:').hasMatch(log)) {
    add(const DiagnosticFinding(
      code: 'tls',
      title: 'TLS certificate verification failed',
      detail: 'Check the phone date and time, the network or proxy, and SSL_CERT_FILE settings.',
      severity: DiagnosticSeverity.warning,
    ));
  }
  if (RegExp(r'http 401|http 403|\bunauthorized\b|invalid api key|incorrect api key').hasMatch(log)) {
    add(const DiagnosticFinding(
      code: 'auth',
      title: 'A provider rejected the request',
      detail: 'Check the model key, the provider plan or workspace permissions, then test the connection.',
      severity: DiagnosticSeverity.warning,
    ));
  }
  if (RegExp(r'context full|context_length_exceeded|too many tokens|maximum context').hasMatch(log)) {
    add(const DiagnosticFinding(
      code: 'context',
      title: 'The model context is full',
      detail: 'Compact the conversation or rewind to an earlier message.',
      severity: DiagnosticSeverity.info,
    ));
  }
  if (RegExp(r'permission denied|eacces|operation not permitted').hasMatch(log)) {
    add(const DiagnosticFinding(
      code: 'permission',
      title: 'A file operation was denied',
      detail: 'Check the /sdcard permission and that the project folder is trusted.',
      severity: DiagnosticSeverity.warning,
    ));
  }
  if (RegExp(r'etxtbsy|text file busy').hasMatch(log)) {
    add(const DiagnosticFinding(
      code: 'busy_binary',
      title: 'A runtime binary was busy',
      detail: 'Restart the engine; the next launch replaces the binary atomically.',
      severity: DiagnosticSeverity.warning,
    ));
  }
  if (findings.isEmpty) {
    findings.add(const DiagnosticFinding(
      code: 'no_obvious_issue',
      title: 'No obvious problem found',
      detail: 'Logs do not match known failure patterns. Review the full log or share the ZIP.',
      severity: DiagnosticSeverity.info,
    ));
  }
  return findings;
}

/// Masks tokens and common API key shapes before diagnostics leave the phone.
String redactDiagnostics(String input, {String mask = '***'}) {
  var text = input;
  text = text.replaceAllMapped(RegExp(r'([?&]?\btoken=)[^&\s]+', caseSensitive: false), (match) => '${match[1]}$mask');
  text = text.replaceAllMapped(RegExp(r'([?&]key=)[^&\s]+', caseSensitive: false), (match) => '${match[1]}$mask');
  text = text.replaceAllMapped(RegExp(r'((?:https?|wss?)://)[^/\s@]+@', caseSensitive: false), (match) => '${match[1]}$mask@');
  text = text.replaceAllMapped(RegExp(r'(Bearer\s+)\S+', caseSensitive: false), (match) => '${match[1]}$mask');
  text = text.replaceAllMapped(RegExp(r'(Authorization:\s*(?:Basic|Token|Digest)\s+)\S+', caseSensitive: false), (match) => '${match[1]}$mask');
  text = text.replaceAllMapped(RegExp(r'(x-api-key\s*:\s*)\S+', caseSensitive: false), (match) => '${match[1]}$mask');
  text = text.replaceAllMapped(
    RegExp(r'''((?:[A-Za-z0-9_-]*(?:api[_-]?key|apikey|password|passwd|secret|token)[A-Za-z0-9_-]*)\s*[:=]\s*)["']?[^\s&"']+''', caseSensitive: false),
    (match) => '${match[1]}$mask',
  );
  text = text.replaceAllMapped(RegExp(r'(Cookie:\s*)[^\n]+', caseSensitive: false), (match) => '${match[1]}$mask');
  text = text.replaceAllMapped(
    RegExp(r'("(?:[A-Za-z0-9_-]*(?:token|api[_-]?key|apikey|password|secret|authorization|credential)[A-Za-z0-9_-]*)"\s*:\s*")[^"]*(")', caseSensitive: false),
    (match) => '${match[1]}$mask${match[2]}',
  );
  text = text.replaceAll(RegExp(r'\b(?:sk-[A-Za-z0-9_-]{8,}|gh[pousr]_[A-Za-z0-9]{8,}|github_pat_[A-Za-z0-9_]{8,}|AIza[A-Za-z0-9_-]{8,}|hf_[A-Za-z0-9]{8,}|xai-[A-Za-z0-9_-]{8,}|glpat-[A-Za-z0-9_-]{8,}|AKIA[0-9A-Z]{12,}|eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+)'), mask);
  return text;
}

Uint8List buildDiagnosticsZip({
  required String appVersion,
  required String engineVersion,
  required RuntimeStatus runtime,
  required String engineLog,
  required String platform,
  DateTime? generatedAt,
  List<DiagnosticFinding> findings = const [],
}) {
  final at = (generatedAt ?? DateTime.now()).toUtc();
  final manifest = <String, Object?>{
    'schema': 1,
    'generated_at': at.toIso8601String(),
    'app_version': appVersion,
    'engine_version': engineVersion,
    'platform': platform,
    'runtime': {
      'phase': runtime.phase,
      'installed': runtime.installed,
      'version': runtime.version ?? '',
    },
    'log_bytes': utf8.encode(engineLog).length,
    'finding_codes': findings.map((finding) => finding.code).toList(),
  };
  final summary = [
    'Freehand diagnostics',
    'Generated: ${manifest['generated_at']}',
    'App: $appVersion',
    'Engine: $engineVersion',
    'Platform: $platform',
    'Runtime: ${runtime.phase}${runtime.installed ? ' (installed)' : ''}',
    '',
    'Engine logs are redacted for tokens and common key shapes, but may still',
    'contain conversation text or file paths. Review before sharing.',
  ].join('\n');
  final archive = Archive();
  void add(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('manifest.json', const JsonEncoder.withIndent('  ').convert(manifest));
  add('summary.txt', summary);
  add('engine.log', redactDiagnostics(engineLog));
  add('analysis.txt', findings.isEmpty
      ? 'No analysis was generated.\n'
      : '${findings.map((finding) => '[${finding.severity.name}] ${finding.title}\n${finding.detail}').join('\n\n')}\n');
  return ZipEncoder().encodeBytes(archive);
}

/// A redacted snapshot that the person can explicitly send to a new chat with their model.
String diagnosticsPrompt({
  required String appVersion,
  required String engineVersion,
  required RuntimeStatus runtime,
  required String engineLog,
  required List<DiagnosticFinding> findings,
}) {
  final redacted = redactDiagnostics(engineLog).trim();
  final log = redacted.length > 8000 ? redacted.substring(redacted.length - 8000) : redacted;
  return [
    'Analyze this Freehand Android diagnostics snapshot. Identify the likely cause and next steps.',
    'Do not invent facts that are not in the snapshot.',
    '',
    'App: $appVersion',
    'Engine: $engineVersion',
    'Platform: Android',
    'Runtime: ${runtime.phase}${runtime.installed ? ' (installed)' : ''}',
    '',
    'Local findings:',
    if (findings.isEmpty) '- none' else ...findings.map((finding) => '- [${finding.severity.name}] ${finding.title}: ${finding.detail}'),
    '',
    'Redacted engine log (tail):',
    log.isEmpty ? '(empty)' : log,
  ].join('\n');
}
