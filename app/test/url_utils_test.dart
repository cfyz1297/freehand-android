import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/url_utils.dart';

void main() {
  test('external links allow https and loopback http only', () {
    expect(externalHttpUri('https://auth.openai.com/authorize').toString(), 'https://auth.openai.com/authorize');
    expect(externalHttpUri('http://127.0.0.1:1234/preview'), isNotNull);
    expect(externalHttpUri('http://localhost:1234/preview'), isNotNull);
    expect(externalHttpUri('http://example.com/'), isNull);
    expect(externalHttpUri('https://user:pass@example.com/'), isNull);
    expect(externalHttpUri('intent://evil'), isNull);
    expect(externalHttpUri('javascript:alert(1)'), isNull);
    expect(externalHttpUri('mailto:a@b.c'), isNull);
    expect(externalHttpUri(''), isNull);
  });
}
