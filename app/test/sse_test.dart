import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/sse.dart';

void main() {
  group('SseParser', () {
    test('dispatches one event with id and data', () {
      final parser = SseParser();
      expect(parser.addLine('id: 7'), isNull);
      expect(parser.addLine('event: hello'), isNull);
      expect(parser.addLine('data: {"type":"hello"}'), isNull);
      final message = parser.addLine('');
      expect(message, isNotNull);
      expect(message!.id, '7');
      expect(message.event, 'hello');
      expect(message.data, '{"type":"hello"}');
    });

    test('joins multi-line data and ignores comments', () {
      final parser = SseParser();
      parser.addLine(': ping');
      parser.addLine('data: first');
      parser.addLine('data: second');
      final message = parser.addLine('');
      expect(message!.data, 'first\nsecond');
      expect(message.event, isNull);
    });

    test('keeps the last id for the next event', () {
      final parser = SseParser();
      parser.addLine('id: 4');
      parser.addLine('data: a');
      expect(parser.addLine('')!.id, '4');
      parser.addLine('data: b');
      final second = parser.addLine('');
      expect(second!.id, '4');
    });

    test('handles CRLF and an empty dispatch', () {
      final parser = SseParser();
      parser.addLine('data: value\r');
      final message = parser.addLine('\r');
      expect(message!.data, 'value');
      expect(parser.addLine(''), isNull);
    });

    test('notifies a callback', () {
      SseMessage? seen;
      final parser = SseParser(onMessage: (message) => seen = message);
      parser.addLine('data: x');
      parser.addLine('');
      expect(seen?.data, 'x');
    });
  });
}
