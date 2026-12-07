import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('sends the bearer token and decodes JSON', () async {
    late http.Request seen;
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1234/?token=x',
      token: 'secret',
      httpClient: MockClient((request) async {
        seen = request;
        return http.Response(jsonEncode({'sessions': [], 'projects': []}), 200,
            headers: {'content-type': 'application/json'});
      }),
    );
    final overview = await client.overview(cwd: '/root/workspace');
    expect(seen.headers['Authorization'], 'Bearer secret');
    expect(seen.url.toString(), contains('/api/state'));
    expect(seen.url.queryParameters['cwd'], '/root/workspace');
    expect(overview.projects, isEmpty);
  });

  test('maps API errors to ApiException', () async {
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async => http.Response(jsonEncode({
        'error': 'Trust this folder?',
        'code': 'needs_trust',
        'project': '/tmp/p',
      }), 409)),
    );
    expect(
      () => client.createSession(cwd: '/tmp/p'),
      throwsA(isA<ApiException>()
          .having((e) => e.code, 'code', 'needs_trust')
          .having((e) => e.project, 'project', '/tmp/p')),
    );
  });

  test('normalizes the base URL to its origin', () {
    final client = FreehandClient(baseUrl: 'http://127.0.0.1:9876/?token=abc', token: 'abc');
    expect(client.uri('/api/ping').toString(), 'http://127.0.0.1:9876/api/ping');
    expect(client.origin.toString(), 'http://127.0.0.1:9876');
  });

  test('parses an SSE stream into typed events', () async {
    final sse = 'id: 1\nevent: hello\ndata: {"type":"hello","state":{"id":"s","cwd":"/","title":""}}\n\n'
        'id: 2\ndata: {"type":"text","delta":"hi"}\n\n'
        ': ping\n\n';
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: _StreamingClient(sse),
    );
    final events = await client.events('s').toList();
    expect(events, hasLength(2));
    expect(events.first.type, 'hello');
    expect(events.first.seq, 1);
    expect(events.last.delta, 'hi');
  });
}

class _StreamingClient extends http.BaseClient {
  _StreamingClient(this.body);
  final String body;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(Stream.value(utf8.encode(body)), 200,
          headers: {'content-type': 'text/event-stream'});
}
