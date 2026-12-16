import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/models.dart';

void main() {
  test('Overview parses the sidebar and merges sessions without duplicates', () {
    final overview = Overview.fromJson({
      'version': '0.1.5',
      'cwd': '/root/workspace',
      'home': '/root',
      'model': 'gpt',
      'reasoning_effort': 'high',
      'models_scope': 'x',
      'service': 'OpenAI API',
      'connection': 'current',
      'no_project': {
        'path': null,
        'name': 'No project',
        'sessions': [
          {'id': 'a', 'title': 'One', 'project': 'No project', 'asks': 1},
        ],
        'count': 1,
      },
      'projects': [
        {
          'path': '/tmp/proj',
          'name': 'proj',
          'count': 1,
          'sessions': [
            {'id': 'b', 'title': 'Two', 'project': 'proj', 'pinned': true},
          ],
        },
      ],
      'pinned': [
        {'id': 'b', 'title': 'Two', 'project': 'proj', 'pinned': true},
      ],
      'efforts': ['low', 'high'],
      'ready': true,
      'git': true,
    });
    expect(overview.noProject.sessions, hasLength(1));
    expect(overview.projects.single.sessions.single.displayTitle, 'Two');
    expect(overview.allSessions.map((s) => s.id), ['b', 'a']);
    expect(overview.efforts, ['low', 'high']);
  });

  test('SessionState reads a real state payload', () {
    final state = SessionState.fromJson({
      'id': 's1',
      'title': '',
      'cwd': '/root/workspace',
      'busy': true,
      'reasoning_effort': 'xhigh',
      'efforts': ['low', 'xhigh'],
      'model': 'gpt-6',
      'context_tokens': 1200,
      'context_window': 500000,
      'cost': r'$0.04',
      'queued': ['hello'],
      'queued_messages': [
        {'text': 'hello'}
      ],
      'since': 1700000000,
    });
    expect(state.displayTitle, 'New conversation');
    expect(state.busy, isTrue);
    expect(state.effort, 'xhigh');
    expect(state.contextTokens, 1200);
    expect(state.since, isNotNull);
    expect(state.queued.single, 'hello');
  });

  test('Changes and GitStatus parse', () {
    final changes = Changes.fromJson({
      'files': [
        {'path': 'a.txt', 'status': 'M', 'staged': true},
      ],
      'patch': 'diff --git a/a.txt b/a.txt',
      'label': 'turn 1',
    });
    expect(changes.files.single.staged, isTrue);
    expect(changes.patch, contains('diff'));

    final git = GitStatus.fromJson({
      'root': '/tmp/p',
      'branch': 'main',
      'branches': ['main', 'dev'],
      'files': [],
      'log': 'abc\tx',
      'ahead': 1,
    });
    expect(git.clean, isTrue);
    expect(git.branches, ['main', 'dev']);
    expect(git.ahead, 1);

    final staged = GitFile.fromJson({'path': 'lib/a.dart', 'index': 'M', 'worktree': ' '});
    expect(staged.staged, isTrue);
    expect(staged.code, 'M ');
    final working = GitFile.fromJson({'path': 'lib/a.dart', 'index': ' ', 'worktree': 'M'});
    expect(working.staged, isFalse);
    final untracked = GitFile.fromJson({'path': 'new.txt', 'index': '?', 'worktree': '?'});
    expect(untracked.staged, isFalse);
    expect(untracked.code, '??');
  });

  test('RuntimeStatus recognizes running and failure', () {
    final running = RuntimeStatus.fromJson({
      'phase': 'running',
      'url': 'http://127.0.0.1:1234',
      'token': 't',
      'version': '0.1.5',
      'installed': true,
    });
    expect(running.running, isTrue);
    expect(running.busy, isFalse);
    final failed = RuntimeStatus.fromJson({'phase': 'error', 'error': 'boom'});
    expect(failed.failed, isTrue);
  });

  test('ModelsReply accepts model IDs as strings or objects', () {
    final reply = ModelsReply.fromJson({
      'models': [
        'deepseek-v4.1-flash',
        {'id': 'kimi-k3', 'label': 'Kimi K3', 'description': 'Fast'},
        {'id': '', 'label': 'Broken'},
      ],
      'current': 'kimi-k3',
      'models_scope': 'scope',
      'efforts': {
        'kimi-k3': ['low', 'high'],
      },
    });
    expect(reply.models.map((m) => m.id), ['deepseek-v4.1-flash', 'kimi-k3']);
    expect(reply.models.first.label, 'deepseek-v4.1-flash');
    expect(reply.models.first.description, isEmpty);
    expect(reply.models.last.label, 'Kimi K3');
    expect(reply.models.last.description, 'Fast');
    expect(reply.efforts['kimi-k3'], ['low', 'high']);
  });
}
