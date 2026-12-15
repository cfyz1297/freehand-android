import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/diagnostics.dart';
import 'package:freehand_app/data/models.dart';

void main() {
  test('redactDiagnostics hides tokens, bearer headers and API keys', () {
    const raw = 'GET http://127.0.0.1:1234/?token=secret-token&x=1';
    expect(redactDiagnostics(raw), isNot(contains('secret-token')));
    expect(redactDiagnostics(raw), contains('token=***'));
    expect(redactDiagnostics('Authorization: Bearer abc.def.ghi'), isNot(contains('abc.def.ghi')));
    expect(redactDiagnostics('{"api_key":"sk-very-secret-key"}'), isNot(contains('sk-very-secret-key')));
    expect(redactDiagnostics('use sk-1234567890abcdef and ghp_abcdefghijk'), isNot(contains('sk-1234567890abcdef')));
    expect(redactDiagnostics('use sk-1234567890abcdef and ghp_abcdefghijk'), isNot(contains('ghp_abcdefghijk')));
    expect(redactDiagnostics('Authorization: Basic dXNlcjpwYXNz'), isNot(contains('dXNlcjpwYXNz')));
    expect(redactDiagnostics('Authorization: Digest username=abc'), isNot(contains('username=abc')));
    expect(redactDiagnostics('api_key=abcdef123456'), isNot(contains('abcdef123456')));
    expect(redactDiagnostics('api_key: abcdef123456 and password: hunter2'), isNot(contains('abcdef123456')));
    expect(redactDiagnostics('api_key: abcdef123456 and password: hunter2'), isNot(contains('hunter2')));
    expect(redactDiagnostics('https://user:pass@example.com/?key=abcdef123456'), isNot(contains('user:pass')));
    expect(redactDiagnostics('https://user:pass@example.com/?key=abcdef123456'), isNot(contains('abcdef123456')));
    expect(redactDiagnostics('{"access_token":"abc123","client_secret":"xyz","refresh_token":"r1"}'), isNot(contains('abc123')));
    expect(redactDiagnostics('{"access_token":"abc123","client_secret":"xyz","refresh_token":"r1"}'), isNot(contains('xyz')));
    expect(redactDiagnostics('{"access_token":"abc123","client_secret":"xyz","refresh_token":"r1"}'), isNot(contains('"r1"')));
    expect(redactDiagnostics('x-api-key: abcdef123456'), isNot(contains('abcdef123456')));
    expect(redactDiagnostics('Cookie: session=abcdef123456'), isNot(contains('abcdef123456')));
    for (final secret in ['hf_abcdefgh12345678', 'xai-abcdefgh1234', 'glpat-abcdefgh1234', 'AKIAIOSFODNN7EXAMPLE']) {
      expect(redactDiagnostics('key $secret'), isNot(contains(secret)));
    }
    expect(redactDiagnostics('plain conversation text'), 'plain conversation text');
  });

  test('diagnostics ZIP contains manifest, summary and redacted log', () {
    final findings = analyzeDiagnostics(
      runtime: const RuntimeStatus(phase: 'running', installed: true, version: '0.1.5'),
      engineLog: 'Not enough free space: 10 MB available',
    );
    final bytes = buildDiagnosticsZip(
      appVersion: '0.6.0',
      engineVersion: '0.1.5',
      runtime: const RuntimeStatus(phase: 'running', installed: true, version: '0.1.5'),
      engineLog: 'ready at http://127.0.0.1:1/?token=secret\napi_key=sk-1234567890abcdef',
      platform: 'Android',
      generatedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
      findings: findings,
    );
    final archive = ZipDecoder().decodeBytes(bytes);
    final names = archive.files.map((file) => file.name).toSet();
    expect(names, {'manifest.json', 'summary.txt', 'engine.log', 'analysis.txt'});
    final manifest = jsonDecode(utf8.decode(archive.findFile('manifest.json')!.content as List<int>));
    expect(manifest['schema'], 1);
    expect(manifest['app_version'], '0.6.0');
    expect(manifest['engine_version'], '0.1.5');
    expect(manifest['runtime']['phase'], 'running');
    expect(manifest['generated_at'], '2026-01-02T03:04:05.000Z');
    expect(manifest['finding_codes'], ['storage']);
    final log = utf8.decode(archive.findFile('engine.log')!.content as List<int>);
    expect(log, isNot(contains('secret')));
    expect(log, isNot(contains('sk-1234567890abcdef')));
    final summary = utf8.decode(archive.findFile('summary.txt')!.content as List<int>);
    expect(summary, contains('Freehand diagnostics'));
    expect(summary, contains('Review before sharing'));
    final analysis = utf8.decode(archive.findFile('analysis.txt')!.content as List<int>);
    expect(analysis, contains('[error] Not enough free storage'));
  });

  test('analyzeDiagnostics maps known failures and redacts runtime errors', () {
    final storage = analyzeDiagnostics(
      runtime: const RuntimeStatus(phase: 'error', error: 'Not enough free space: token=secret'),
      engineLog: 'not enough free space',
    );
    expect(storage.map((f) => f.code), containsAll(['runtime_error', 'storage']));
    expect(storage.first.detail, isNot(contains('secret')));
    expect(storage.first.severity, DiagnosticSeverity.error);

    final auth = analyzeDiagnostics(
      runtime: const RuntimeStatus(phase: 'running', installed: true),
      engineLog: 'HTTP 401 invalid api key',
    );
    expect(auth.single.code, 'auth');
    expect(auth.single.severity, DiagnosticSeverity.warning);

    final none = analyzeDiagnostics(
      runtime: const RuntimeStatus(phase: 'running', installed: true),
      engineLog: 'everything is fine',
    );
    expect(none.single.code, 'no_obvious_issue');
    expect(none.single.severity, DiagnosticSeverity.info);
  });

  test('analyzeDiagnostics catches context, TLS and permission hints', () {
    final findings = analyzeDiagnostics(
      runtime: const RuntimeStatus(phase: 'running', installed: true),
      engineLog: 'CERTIFICATE_VERIFY_FAILED\ncontext_length_exceeded\nPermission denied\nETXTBSY',
    );
    expect(findings.map((f) => f.code), containsAll(['tls', 'context', 'permission', 'busy_binary']));
  });

  test('diagnosticsPrompt redacts the log and keeps findings', () {
    final findings = analyzeDiagnostics(
      runtime: const RuntimeStatus(phase: 'error', error: 'token=secret'),
      engineLog: 'HTTP 401 sk-1234567890abcdef',
    );
    final prompt = diagnosticsPrompt(
      appVersion: '0.6.0',
      engineVersion: '0.1.5',
      runtime: const RuntimeStatus(phase: 'error', error: 'token=secret'),
      engineLog: 'GET /?token=secret\n${'x' * 9000}\nHTTP 401 sk-1234567890abcdef',
      findings: findings,
    );
    expect(prompt, contains('HTTP 401'));
    expect(prompt, contains('- [error] The local engine reported an error'));
    expect(prompt, isNot(contains('secret')));
    expect(prompt, isNot(contains('sk-1234567890abcdef')));
    expect(prompt.length, lessThan(9500));
  });
}
