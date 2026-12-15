import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/chat_timeline.dart';
import 'package:freehand_app/data/models.dart';

void main() {
  test('timeline handles shells, tools, notes, suggestions and external loads', () {
    final timeline = ChatTimeline();
    timeline.apply(TimelineEvent('assistant', {'text': 'first'}));
    timeline.apply(TimelineEvent('text', {'delta': ''}));
    timeline.apply(TimelineEvent('refusal', {}));
    timeline.apply(TimelineEvent('retry', {'reason': 'try again'}));
    timeline.apply(TimelineEvent('error', {'message': 'boom'}));
    timeline.apply(TimelineEvent('compaction', {'note': 'compacted'}));
    timeline.apply(TimelineEvent('edit', {'text': 'edited'}));
    timeline.apply(TimelineEvent('finish', {'summary': 'done'}));
    timeline.apply(TimelineEvent('shell_start', {'command': 'ls'}));
    timeline.apply(TimelineEvent('shell', {'output': 'files', 'rc': 0, 'shared': false}));
    timeline.apply(TimelineEvent('shell', {'command': 'pwd', 'output': '/w', 'rc': 1}));
    timeline.apply(TimelineEvent('suggestion', {'status': 'ready', 'text': 'next step'}));
    timeline.apply(TimelineEvent('suggestion', {'status': 'busy', 'text': 'ignored'}));
    timeline.apply(TimelineEvent('tool_start', {'name': 'bash', 'args': {'command': 'ls'}}));
    timeline.apply(TimelineEvent('tool_output', {'delta': 'partial'}));
    timeline.apply(TimelineEvent('tool_end', {'name': 'bash', 'output': 'failed', 'ok': false, 'status': 'error'}));
    timeline.apply(TimelineEvent('tool_end', {'name': 'other', 'output': 'ok', 'ok': true}));
    timeline.apply(TimelineEvent('reasoning', {'delta': 'thinking'}));
    timeline.apply(TimelineEvent('thought', {'text': 'thought'}));
    timeline.apply(TimelineEvent('block_end', {}));
    timeline.apply(TimelineEvent('unknown_event', {'x': 1}));
    expect(timeline.suggestion, 'next step');
    expect(timeline.streaming, isFalse);
    expect(timeline.entries.whereType<ShellEntry>().length, 2);
    expect(timeline.entries.whereType<ToolEntry>().length, 2);
    expect(timeline.entries.whereType<NoteEntry>().any((e) => e.kind == 'retry'), isTrue);
    expect(timeline.entries.whereType<NoteEntry>().any((e) => e.kind == 'error'), isTrue);

    timeline.apply(TimelineEvent('external', {
      'state': {'id': 'x', 'title': 'External', 'cwd': '/w'},
      'history': [
        {'type': 'user', 'text': 'hello', 'at': 1765000000},
      ],
    }));
    expect(timeline.state!.id, 'x');
    expect(timeline.entries.whereType<UserEntry>().single.text, 'hello');
    timeline.apply(TimelineEvent('idle', {'state': {'id': 'x', 'title': 'Idle', 'cwd': '/w'}}));
    expect(timeline.state!.title, 'Idle');

    final blocks = ChatTimeline()
      ..apply(TimelineEvent('user', {'text': 'question'}))
      ..apply(TimelineEvent('assistant', {'text': 'answer'}))
      ..apply(TimelineEvent('turn_end', {'status': 'error'}));
    final built = blocks.blocks();
    expect(built.where((b) => b.isUser).length, 1);
    expect(built.where((b) => b.isAnswer).length, 1);
    expect(built.where((b) => b.isActivity).length, 1);
  });
}
