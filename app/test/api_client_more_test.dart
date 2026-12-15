import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('client covers project, commands, shell, settings, provider and MCP helpers', () async {
    final requests = <http.Request>[];
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        requests.add(request);
        switch (request.url.path) {
          case '/api/projects':
            return http.Response(jsonEncode({'path': '/p'}), 200);
          case '/api/commands':
            return http.Response(jsonEncode({
              'commands': [
                {'name': '/help', 'description': 'Help'},
              ],
            }), 200);
          case '/api/files':
            return http.Response(jsonEncode({'files': ['a.txt']}), 200);
          case '/api/settings':
            return http.Response(jsonEncode({'model': 'gpt-6'}), 200);
          case '/api/mcp/test/tools':
            return http.Response(jsonEncode({
              'tools': [
                {'name': 'read_file'},
              ],
            }), 200);
          case '/api/mcp':
            return http.Response(jsonEncode({'ok': true}), 200);
          default:
            return http.Response(jsonEncode({'id': 'b1'}), 200);
        }
      }),
    );
    expect(await client.project('/p'), '/p');
    await client.trust('/p');
    expect((await client.commands(cwd: '/p', session: 's')).first.name, '/help');
    expect(await client.files(cwd: '/p', q: 'a'), ['a.txt']);
    await client.shell('s', 'ls', share: false);
    await client.flag('s', 'pinned', true);
    expect(await client.branch('s', 2), 'b1');
    expect(await client.settingsSave('model', 'gpt-6'), 'gpt-6');
    await client.login('openai', key: 'sk-test', makeDefault: true);
    await client.logout('openai');
    await client.useProvider('openai');
    await client.mcpAdd(name: 'test', commandLine: 'node server.js');
    await client.mcpRemove('test');
    expect((await client.mcpTools('test')).single['name'], 'read_file');
    expect(requests.any((r) => r.url.path == '/api/trust'), isTrue);
    expect(requests.any((r) => r.url.path == '/api/sessions/s/branch'), isTrue);
    expect(requests.any((r) => r.url.path == '/api/mcp/test/tools'), isTrue);
  });

  test('client decodes workbench helpers, bytes and terminal actions', () async {
    final requests = <http.Request>[];
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/workbench/files') {
          return http.Response(jsonEncode({'root': '/w', 'folder': '/w', 'items': []}), 200);
        }
        if (request.url.path == '/api/workbench/git') {
          if (request.method == 'GET') {
            return http.Response(jsonEncode({'root': '/w', 'branch': 'main', 'branches': [], 'files': []}), 200);
          }
          return http.Response(jsonEncode({'ok': true}), 200);
        }
        if (request.url.path == '/api/workbench/terminals') {
          return http.Response(jsonEncode({
            'items': [
              {'id': 't1', 'cwd': '/w', 'owner': 's', 'output': 'hi', 'cursor': 2},
            ],
          }), 200);
        }
        if (request.url.path == '/api/workbench/terminal') {
          return http.Response(jsonEncode({'id': 't1', 'cwd': '/w', 'owner': 's', 'output': 'hi', 'cursor': 2}), 200);
        }
        if (request.url.path == '/api/workbench/action') {
          return http.Response(jsonEncode({'ok': true}), 200);
        }
        if (request.url.path == '/api/workbench/limits') {
          return http.Response(jsonEncode({'ok': true}), 200);
        }
        if (request.url.path == '/api/sessions/s/file-preview') {
          return http.Response(jsonEncode({'kind': 'text', 'text': 'hi'}), 200);
        }
        return http.Response.bytes([1, 2, 3], 200);
      }),
    );
    expect((await client.workbenchFiles('s')).items, isEmpty);
    expect((await client.git('s')).branch, 'main');
    expect(await client.gitAction('s', 'stage', paths: ['a']), {'ok': true});
    expect(await client.workbenchAction('action', {'x': 1}), {'ok': true});
    expect(await client.workbenchGet('limits', query: {'fresh': '1'}), {'ok': true});
    expect((await client.terminals('s', after: 3)).single.output, 'hi');
    expect((await client.startTerminal('s', command: 'bash')).id, 't1');
    await client.terminalInput('s', 't1', 'x');
    await client.terminalResize('s', 't1', 20, 80);
    await client.terminalClose('s', 't1');
    expect((await client.filePreview('s', '/w/a.txt'))['text'], 'hi');
    expect(await client.fileBytes('s', '/w/a.txt'), [1, 2, 3]);
    expect(await client.downloadBytes('s', '/w/a.txt'), [1, 2, 3]);
    expect(await client.imageBytes('s', 'a.png'), [1, 2, 3]);
    expect(requests.any((r) => r.url.path.endsWith('/file')), isTrue);
  });

  test('client maps event stream HTTP errors with code and message', () async {
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        return http.Response(jsonEncode({'error': 'stream denied', 'code': 'forbidden'}), 403);
      }),
    );
    await expectLater(
      client.events('s').toList(),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'stream denied')
          .having((e) => e.code, 'code', 'forbidden')),
    );
  });
}
