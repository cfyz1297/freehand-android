import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/data/models.dart';
import 'package:freehand_app/ui/chat/pickers.dart';

import 'support/screen_test_helpers.dart';

void main() {
  testWidgets('model picker selects a model and reasoning effort', (tester) async {
    (String, String)? result;
    const reply = ModelsReply(
      models: [
        ModelInfo(id: 'gpt-6', label: 'GPT-6', description: 'Fast'),
        ModelInfo(id: 'gpt-5', label: 'GPT-5'),
      ],
      current: 'gpt-6',
      modelsScope: 'scope',
      efforts: {
        'gpt-6': ['low', 'high'],
      },
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              result = await showModelPicker(
                context,
                current: 'gpt-6',
                effort: 'low',
                efforts: const [],
                reply: reply,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Model'), findsOneWidget);
    expect(find.text('GPT-6'), findsOneWidget);
    expect(find.text('Fast'), findsOneWidget);
    expect(find.text('Reasoning effort'), findsOneWidget);

    await tester.tap(find.text('GPT-5'));
    await tester.pump();
    await tester.tap(find.text('high'));
    await tester.pump();
    await tester.tap(find.text('Use this model'));
    await tester.pumpAndSettle();
    expect(result, ('gpt-5', 'high'));
  });

  testWidgets('model picker handles an empty model list', (tester) async {
    (String, String)? result;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              result = await showModelPicker(
                context,
                current: 'current-model',
                effort: 'low',
                efforts: const ['low'],
                reply: const ModelsReply(models: [], current: 'current-model', modelsScope: '', efforts: {}),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No model list yet'), findsOneWidget);
    await tester.tap(find.text('Use this model'));
    await tester.pumpAndSettle();
    expect(result, ('current-model', 'low'));
  });

  testWidgets('project picker returns no project, an existing project and a new folder', (tester) async {
    (String?, bool)? result;
    final overview = Overview.fromJson(overviewJson(projects: [
      {'path': '/p1', 'name': 'Project One', 'sessions': [], 'count': 1},
    ]));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              result = await showProjectPicker(context, overview, currentPath: '/p2');
            },
            child: const Text('open folder'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open folder'));
    await tester.pumpAndSettle();
    expect(find.text('Project One'), findsOneWidget);
    await tester.tap(find.text('No project'));
    await tester.pumpAndSettle();
    expect(result, (null, true));

    await tester.tap(find.text('open folder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Project One'));
    await tester.pumpAndSettle();
    expect(result, ('/p1', false));

    await tester.tap(find.text('open folder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a folder'));
    await tester.pumpAndSettle();
    expect(find.text('Folder inside the phone'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '/new-project');
    await tester.tap(find.text('Use folder'));
    await tester.pumpAndSettle();
    expect(result, ('/new-project', false));
  });
}
