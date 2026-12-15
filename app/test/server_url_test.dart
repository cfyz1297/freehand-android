import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/server_url.dart';

void main() {
  test('loopback http and any https are accepted', () {
    expect(parseServerUrl('http://127.0.0.1:4096/?token=ignored').toString(), 'http://127.0.0.1:4096');
    expect(parseServerUrl('http://localhost:4096').toString(), 'http://localhost:4096');
    expect(parseServerUrl('https://freehand.example.com/path?x=1').toString(), 'https://freehand.example.com');
  });

  test('remote cleartext, credentials in URL and malformed URLs are rejected', () {
    expect(() => parseServerUrl('http://192.168.1.2:4096'), throwsFormatException);
    expect(() => parseServerUrl('http://example.com'), throwsFormatException);
    expect(() => parseServerUrl('http://[::1]:4096'), throwsFormatException);
    expect(() => parseServerUrl('https://user:pass@example.com'), throwsFormatException);
    expect(() => parseServerUrl('ftp://example.com'), throwsFormatException);
    expect(() => parseServerUrl('not a url'), throwsFormatException);
    expect(() => parseServerUrl(''), throwsFormatException);
  });

  test('safeHttpBase keeps provider paths but rejects remote cleartext', () {
    expect(safeHttpBase('https://gateway.example.com/v1/').toString(), 'https://gateway.example.com/v1/');
    expect(safeHttpBase('http://127.0.0.1:11434/v1').toString(), 'http://127.0.0.1:11434/v1');
    expect(safeHttpBase('http://gateway.example.com/v1'), isNull);
    expect(safeHttpBase('https://user:pass@gateway.example.com'), isNull);
  });
}
