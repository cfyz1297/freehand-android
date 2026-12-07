/// A server-sent-events parser, kept free of Flutter so it can be tested on its own.
class SseMessage {
  const SseMessage({this.id, this.event, required this.data});
  final String? id;
  final String? event;
  final String data;
}

class SseParser {
  SseParser({void Function(SseMessage message)? onMessage}) : _onMessage = onMessage;

  final void Function(SseMessage message)? _onMessage;
  final StringBuffer _data = StringBuffer();
  String? _event;
  String? _id;
  bool _hasData = false;

  /// Feeds one decoded line (without its newline). Returns a message when a blank line completes one.
  SseMessage? addLine(String rawLine) {
    final line = rawLine.endsWith('\r') ? rawLine.substring(0, rawLine.length - 1) : rawLine;
    if (line.isEmpty) return _dispatch();
    if (line.startsWith(':')) return null;
    final colon = line.indexOf(':');
    final field = colon == -1 ? line : line.substring(0, colon);
    var value = colon == -1 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    switch (field) {
      case 'id':
        _id = value;
        break;
      case 'event':
        _event = value;
        break;
      case 'data':
        if (_hasData) _data.write('\n');
        _data.write(value);
        _hasData = true;
        break;
      default:
        break;
    }
    return null;
  }

  SseMessage? _dispatch() {
    if (!_hasData) {
      _event = null;
      return null;
    }
    final message = SseMessage(id: _id, event: _event, data: _data.toString());
    _data.clear();
    _event = null;
    _hasData = false;
    _onMessage?.call(message);
    return message;
  }

  void reset() {
    _data.clear();
    _event = null;
    _id = null;
    _hasData = false;
  }
}
