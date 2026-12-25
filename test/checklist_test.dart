import 'package:flutter/material.dart';
import 'package:flutter_checklist/checklist.dart';
import 'package:flutter_test/flutter_test.dart';

const longText = 'A line that is much too long to be displayed on a single '
    'line, so it has to wrap on several lines to be read entirely';

void main() {
  late List<ChecklistLine>? changed;

  setUp(() => changed = null);

  Future<void> pumpChecklist(
    WidgetTester tester,
    List<String> texts, {
    bool enabled = true,
    bool reorderable = false,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.newline,
    TextDirection textDirection = TextDirection.ltr,
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Directionality(textDirection: textDirection, child: child!),
        ),
        home: Scaffold(
          body: Checklist(
            lines: [for (final text in texts) (text: text, toggled: false)],
            enabled: enabled,
            reorderable: reorderable,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            onChanged: (lines) => changed = lines,
          ),
        ),
      ),
    );
  }

  Finder tile(int index) => find
      .ancestor(of: find.byType(Checkbox), matching: find.byType(ListTile))
      .at(index);

  Finder inTile(int index, Finder finder) =>
      find.descendant(of: tile(index), matching: finder);

  Finder field(int index) => inTile(index, find.byType(TextField));

  List<String>? texts() => changed?.map((line) => line.text).toList();

  /// Focuses the line and simulates a change made by the keyboard.
  Future<void> edit(
    WidgetTester tester,
    int index,
    TextEditingValue before,
    TextEditingValue after,
  ) async {
    await tester.showKeyboard(field(index));
    tester.testTextInput.updateEditingValue(before);
    await tester.pump();
    changed = null;
    tester.testTextInput.updateEditingValue(after);
    await tester.pumpAndSettle();
  }

  TextEditingValue value(
    String text, {
    int? cursor,
    TextRange composing = TextRange.empty,
  }) {
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: cursor ?? text.length),
      composing: composing,
    );
  }

  group('wrapping', () {
    for (final enabled in [true, false]) {
      for (final reorderable in [true, false]) {
        for (final textDirection in TextDirection.values) {
          testWidgets(
              'a long line grows in height (enabled: $enabled, '
              'reorderable: $reorderable, ${textDirection.name})',
              (tester) async {
            await pumpChecklist(
              tester,
              ['Short', longText],
              enabled: enabled,
              reorderable: reorderable,
              textDirection: textDirection,
            );

            expect(tester.getSize(tile(0)).height, 48);
            expect(tester.getSize(tile(1)).height, greaterThan(48 + 24));

            // The first line of the text, the checkbox and the handle are aligned
            final center = tester.getTopLeft(tile(1)).dy + 24;
            expect(tester.getTopLeft(field(1)).dy + 12, center);
            expect(
              tester.getCenter(inTile(1, find.byType(Checkbox))).dy,
              center,
            );

            final handle = inTile(1, find.byIcon(Icons.drag_indicator));
            expect(handle, enabled || reorderable ? findsOne : findsNothing);
            if (enabled || reorderable) {
              expect(tester.getCenter(handle).dy, center);

              // The handle is at the end of the line
              final isRight =
                  tester.getCenter(handle).dx > tester.getCenter(field(1)).dx;
              expect(isRight, textDirection == TextDirection.ltr);
            }
          });
        }
      }
    }

    testWidgets('the delete button is aligned on the first line',
        (tester) async {
      await pumpChecklist(tester, [longText]);
      await tester.showKeyboard(field(0));
      await tester.pumpAndSettle();

      expect(
        tester.getCenter(inTile(0, find.byIcon(Icons.close))).dy,
        tester.getCenter(inTile(0, find.byType(Checkbox))).dy,
      );
    });

    testWidgets('the first line stays aligned with a larger text',
        (tester) async {
      await pumpChecklist(tester, ['Short', longText], textScale: 2);

      // 48 for the line of text, and 8 above and below
      expect(tester.getSize(tile(0)).height, 64);
      for (final index in [0, 1]) {
        expect(
          tester.getCenter(inTile(index, find.byType(Checkbox))).dy,
          tester.getTopLeft(field(index)).dy + 24,
        );
      }
    });

    testWidgets('a line grows while its text is typed', (tester) async {
      await pumpChecklist(tester, ['Short']);
      await tester.enterText(field(0), longText);
      await tester.pumpAndSettle();

      expect(tester.getSize(tile(0)).height, greaterThan(48 + 24));
      expect(texts(), [longText]);
    });
  });

  group('Enter', () {
    testWidgets('adds a line after the current one and focuses it',
        (tester) async {
      await pumpChecklist(tester, ['First', 'Last']);
      await edit(tester, 0, value('First'), value('First\n'));

      expect(texts(), ['First', '', 'Last']);
      final added = tester.widget<EditableText>(
        inTile(1, find.byType(EditableText)),
      );
      expect(added.focusNode.hasFocus, isTrue);
    });

    testWidgets('does not split nor change the text', (tester) async {
      await pumpChecklist(tester, ['First']);
      await edit(
        tester,
        0,
        value('First', cursor: 2),
        value('Fi\nrst', cursor: 3),
      );
      expect(texts(), ['First', '']);

      const selected = TextEditingValue(
        text: 'First',
        selection: TextSelection(baseOffset: 1, extentOffset: 4),
      );
      await edit(tester, 0, selected, value('F\nt', cursor: 2));
      expect(texts(), ['First', '', '']);
    });

    testWidgets('keeps the word corrected by the keyboard', (tester) async {
      await pumpChecklist(tester, ['']);
      await edit(
        tester,
        0,
        value('Say helo', composing: const TextRange(start: 4, end: 8)),
        value('Say hello\n'),
      );

      expect(texts(), ['Say hello', '']);
    });

    testWidgets('only adds one line when the action is also sent',
        (tester) async {
      await pumpChecklist(tester, ['First']);
      await tester.showKeyboard(field(0));
      tester.testTextInput.updateEditingValue(value('First\n'));
      await tester.testTextInput.receiveAction(TextInputAction.newline);
      await tester.pumpAndSettle();

      expect(texts(), ['First', '']);
    });

    testWidgets('adds a line with another action', (tester) async {
      await pumpChecklist(
        tester,
        ['First'],
        textInputAction: TextInputAction.next,
      );
      await tester.showKeyboard(field(0));
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();

      expect(texts(), ['First', '']);
    });

    testWidgets('adds a line with another keyboard', (tester) async {
      await pumpChecklist(
        tester,
        ['First'],
        keyboardType: TextInputType.emailAddress,
      );
      await tester.showKeyboard(field(0));
      expect(
        tester.testTextInput.setClientArgs!['inputAction'],
        'TextInputAction.done',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(texts(), ['First', '']);
    });
  });

  testWidgets('pasting several lines removes the newlines', (tester) async {
    await pumpChecklist(tester, ['First']);
    await edit(tester, 0, value('First'), value('First a\nb\nc\n'));

    expect(texts(), ['First abc']);
  });

  testWidgets('a wrapped line is reordered from its handle', (tester) async {
    await pumpChecklist(tester, [longText, 'Second', 'Third']);

    final gesture = await tester.startGesture(
      tester.getCenter(inTile(0, find.byIcon(Icons.drag_indicator))),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 25));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(texts(), ['Second', 'Third', longText]);
  });
}
