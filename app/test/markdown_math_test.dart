import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/ui/chat/markdown_view.dart';

Widget wrap(String markdown) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: SingleChildScrollView(child: FreehandMarkdown(markdown))),
    );

void main() {
  testWidgets('inline and block math render with text preserved', (tester) async {
    await tester.pumpWidget(wrap(r'''Before $x^2$ after.

$$
\frac{a}{b}
$$'''));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsNWidgets(2));
    expect(find.textContaining('Before'), findsOneWidget);
    expect(find.textContaining(r'$x^2$'), findsNothing);
    expect(find.textContaining(r'\frac{a}{b}'), findsNothing);
  });

  testWidgets('LaTeX delimiter forms render inline and display math', (tester) async {
    await tester.pumpWidget(wrap(r'Value \(a+b\) and \[c+d\] here.'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsNWidgets(2));
    expect(find.textContaining('Value'), findsOneWidget);
  });

  testWidgets('currency ranges, inline code and fenced code are not treated as math', (tester) async {
    await tester.pumpWidget(wrap(
      'Cost \$5 and \$10, ranges \$5-\$10, \$5.00-\$10.00, \$5–\$10, \$5,\$10, \$5 USD-\$10, \$5/mo-\$10, \$1\'000-\$2\'000; code `\$x\$`.\n\n```\n\$\$\nx^2\n\$\$\n```',
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsNothing);
    expect(find.textContaining(r'$5-$10'), findsOneWidget);
    expect(find.textContaining(r'$5.00-$10.00'), findsOneWidget);
    expect(find.textContaining(r'$5–$10'), findsOneWidget);
    expect(find.textContaining(r'$5 USD-$10'), findsOneWidget);
    expect(find.textContaining(r"$1'000-$2'000"), findsOneWidget);
    expect(find.textContaining(r'$x$'), findsOneWidget);
  });

  testWidgets('escaped dollars stay literal', (tester) async {
    await tester.pumpWidget(wrap(r'Escaped \$x\$ here.'));
    await tester.pumpAndSettle();
    expect(find.byType(Math), findsNothing);
    expect(find.textContaining(r'$x$'), findsOneWidget);
  });

  testWidgets('invalid formula falls back to its source instead of crashing', (tester) async {
    await tester.pumpWidget(wrap(r'Broken $\frac{$ formula.'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsOneWidget);
    expect(find.textContaining(r'\frac{'), findsOneWidget);
  });

  testWidgets('unclosed display block does not swallow following text', (tester) async {
    await tester.pumpWidget(wrap('\$\$\nx^2\n\nVisible tail'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsNothing);
    expect(find.textContaining('Visible tail'), findsOneWidget);
  });

  testWidgets('empty and oversized math blocks stay visible as text', (tester) async {
    final longInline = '${r'$'}${'y' * 2001}${r'$'}';
    await tester.pumpWidget(wrap('\$\$\n\$\$\n\n\$\$\n${'x' * 4001}\n\$\$\n\n$longInline'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsNothing);
    expect(find.textContaining(r'$$'), findsWidgets);
    expect(find.textContaining('x' * 4001), findsOneWidget);
    expect(find.textContaining('y' * 2001), findsOneWidget);
  });

  testWidgets('display blocks may put content on the opening and closing lines', (tester) async {
    await tester.pumpWidget(wrap(r'''$$a + b
= c$$

\[d + e
= f\]'''));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsNWidgets(2));
    expect(find.textContaining('= c'), findsNothing);
  });

  testWidgets('long inline math scales down instead of overflowing', (tester) async {
    tester.view.physicalSize = const Size(240, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrap(
      r'$\sum_{i=1}^{100}\frac{x_i^2 + y_i^2}{1 + z_i^2} + \sum_{j=1}^{100}\frac{a_j^2 + b_j^2}{1 + c_j^2}$',
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsOneWidget);
    expect(find.byType(FittedBox), findsOneWidget);
    expect(find.textContaining(r'\sum'), findsNothing);
    expect(tester.getSize(find.byType(FittedBox)).width, lessThanOrEqualTo(240));
  });

  testWidgets('all macro definitions are rejected in every math syntax', (tester) async {
    const names = ['newcommand', 'renewcommand', 'providecommand', 'def', 'edef', 'gdef', 'xdef', 'let', 'futurelet', 'csname'];
    const forms = [
      r'$@{\a}{x}$',
      r'$$@{\a}{x}$$',
      r'\(@{\a}{x}\)',
      r'\[@{\a}{x}\]',
      r'''$$
@{\a}{x}
$$''',
    ];
    final formulas = <String>[];
    for (final name in names) {
      formulas.addAll(forms.map((form) => form.replaceAll('@', '\\$name')));
    }
    await tester.pumpWidget(wrap(formulas.join('\n\n')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsNothing);
    expect(find.textContaining(r'\newcommand'), findsWidgets);
  });

  testWidgets('inline math followed directly by a digit is still math', (tester) async {
    await tester.pumpWidget(wrap(r'$x$2 and $a$1 and $1+1$2'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsNWidgets(3));
    expect(find.textContaining('2'), findsOneWidget);
    expect(find.textContaining('1'), findsOneWidget);
  });

  testWidgets('math with escaped pipes renders inside a GFM table', (tester) async {
    await tester.pumpWidget(wrap(r'''| Norm |
|---|
| $\|x\|$ |'''));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsOneWidget);
  });

  testWidgets('indented code blocks with dollars stay code', (tester) async {
    await tester.pumpWidget(wrap('    \$\$\n    x^2\n    \$\$\n\n    \$y\$'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Math), findsNothing);
    expect(find.textContaining(r'$$'), findsOneWidget);
  });
}
