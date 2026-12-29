import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/chat_timeline.dart';
import 'package:freehand_app/data/models.dart';

TimelineEvent event(String type, [Map<String, dynamic> data = const {}]) => TimelineEvent(type, data);

void main() {
  test('builds history entries', () {
    final timeline = ChatTimeline();
    timeline.reset(history: [
      event('user', {'text': 'hello', 'n': 0}),
      event('assistant', {'text': 'hi'}),
      event('thought', {'text': 'thinking'}),
      event('finish', {'summary': 'done'}),
      event('turn_end', {'status': 'replied'}),
    ]);
    expect(timeline.entries.whereType<UserEntry>().single.text, 'hello');
    expect(timeline.entries.whereType<AssistantEntry>().single.text, 'hi');
    expect(timeline.entries.whereType<ThoughtEntry>().single.text, 'thinking');
    final blocks = timeline.blocks();
    expect(blocks.first.isUser, isTrue);
    expect(blocks.any((b) => b.isAnswer), isTrue);
  });

  test('streams text deltas into one answer and closes it on a tool', () {
    final timeline = ChatTimeline();
    timeline.apply(event('user', {'text': 'go'}));
    timeline.apply(event('text', {'delta': 'A'}));
    timeline.apply(event('text', {'delta': 'B'}));
    timeline.apply(event('tool_start', {'name': 'bash', 'args': {'command': 'ls'}}));
    timeline.apply(event('tool_end', {'name': 'bash', 'output': 'a.txt', 'ok': true}));
    timeline.apply(event('text', {'delta': ' C'}));
    expect(timeline.entries.whereType<AssistantEntry>().map((e) => e.text), ['AB', ' C']);
    final tool = timeline.entries.whereType<ToolEntry>().single;
    expect(tool.command, 'ls');
    expect(tool.output, 'a.txt');
    expect(tool.running, isFalse);
    expect(timeline.state, isNull);
  });

  test('reasoning deltas stay in a thought entry', () {
    final timeline = ChatTimeline();
    timeline.apply(event('reasoning', {'delta': 'one '}));
    timeline.apply(event('reasoning', {'delta': 'two'}));
    expect(timeline.entries.whereType<ThoughtEntry>().single.text, 'one two');
  });

  test('tool output deltas append while running', () {
    final timeline = ChatTimeline();
    timeline.apply(event('tool_start', {'name': 'bash', 'args': {'command': 'make'}}));
    timeline.apply(event('tool_output', {'delta': 'line1\n'}));
    timeline.apply(event('tool_output', {'delta': 'line2'}));
    expect(timeline.entries.whereType<ToolEntry>().single.output, 'line1\nline2');
  });

  test('interrupt marks the answer and adds a note', () {
    final timeline = ChatTimeline();
    timeline.apply(event('text', {'delta': 'partial'}));
    timeline.apply(event('interrupt'));
    final answer = timeline.entries.whereType<AssistantEntry>().single;
    expect(answer.cut, isTrue);
    expect(timeline.entries.whereType<NoteEntry>().single.kind, 'interrupt');
  });

  test('groups work into an activity block', () {
    final timeline = ChatTimeline();
    timeline.apply(event('user', {'text': 'task'}));
    timeline.apply(event('tool_start', {'name': 'bash', 'args': {'command': 'ls'}}));
    timeline.apply(event('tool_end', {'name': 'bash', 'output': 'ok', 'ok': true}));
    timeline.apply(event('text', {'delta': 'done'}));
    final blocks = timeline.blocks();
    expect(blocks[0].isUser, isTrue);
    expect(blocks[1].isActivity, isTrue);
    expect(blocks[2].isAnswer, isTrue);
  });

  test('hello updates state and title events update the title', () {
    final timeline = ChatTimeline();
    timeline.apply(event('hello', {
      'state': {'id': 's', 'title': 't', 'cwd': '/root/workspace', 'busy': false},
    }));
    expect(timeline.state?.id, 's');
    timeline.apply(event('title', {'title': 'Renamed'}));
    expect(timeline.title, 'Renamed');
  });

  test('blocks cache survives streaming deltas and invalidates on new entries', () {
    final timeline = ChatTimeline();
    timeline.apply(event('user', {'text': 'hi', 'n': 0}));
    timeline.apply(event('text', {'delta': 'A'}));
    final first = timeline.blocks();
    expect(first.where((b) => b.isAnswer).single.answer!.text, 'A');

    timeline.apply(event('text', {'delta': 'B'}));
    final second = timeline.blocks();
    expect(identical(first, second), isTrue);
    expect(second.where((b) => b.isAnswer).single.answer!.text, 'AB');

    timeline.apply(event('finish', {'summary': 'done'}));
    expect(identical(second, timeline.blocks()), isFalse);
  });
}
