import 'dart:convert';

import 'package:cat_regions/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'cat_regions.current_game.v2': jsonEncode({
        'puzzle': {
          'size': 6,
          'regions': List<int>.generate(36, (cell) => cell % 6),
          'solution': [1, 3, 5, 0, 2, 4],
        },
        'cats': [1],
        'noCats': [0],
        'mistakes': 2,
        'started': true,
        'showSolution': false,
      }),
      'cat_regions.progress.v2': jsonEncode({'current': 2, 'best': 4}),
    });
  });

  testWidgets('shows compact cat and explicitly labeled mistake counts', (
    tester,
  ) async {
    await tester.pumpWidget(const CatRegionsApp());
    await tester.pumpAndSettle();

    expect(find.text('Cats 1/6'), findsOneWidget);
    expect(find.text('Mistakes 2/3'), findsOneWidget);
    expect(find.text('A'), findsNothing);
    expect(
      find.bySemanticsLabel('Row 1, column 1, color region 1, X'),
      findsOneWidget,
    );
  });

  testWidgets('clicking an existing X removes it without changing mistakes', (
    tester,
  ) async {
    await tester.pumpWidget(const CatRegionsApp());
    await tester.pumpAndSettle();

    final cellFinder = find.byKey(const ValueKey('puzzle-cell-0'));
    await tester.tap(cellFinder);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text('X mark removed.'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Row 1, column 1, color region 1, X'),
      findsNothing,
    );
    expect(
      find.bySemanticsLabel('Row 1, column 1, color region 1'),
      findsOneWidget,
    );
    expect(find.text('Mistakes 2/3'), findsOneWidget);
  });

  testWidgets('a hint softly tints its affected square', (tester) async {
    final preferences = await SharedPreferences.getInstance();
    final game = Map<String, Object?>.from(
      jsonDecode(preferences.getString('cat_regions.current_game.v2')!)
          as Map<Object?, Object?>,
    );
    game['cats'] = <int>[];
    game['noCats'] = [1];
    await preferences.setString(
      'cat_regions.current_game.v2',
      jsonEncode(game),
    );

    await tester.pumpWidget(const CatRegionsApp());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Hint'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hint'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('You marked a correct paw with X'),
      findsOneWidget,
    );
    final highlightedCell = find.descendant(
      of: find.byKey(const ValueKey('puzzle-cell-1')),
      matching: find.byType(DecoratedBox),
    );
    final unhighlightedCell = find.descendant(
      of: find.byKey(const ValueKey('puzzle-cell-7')),
      matching: find.byType(DecoratedBox),
    );
    final highlightedColor =
        (tester.widget<DecoratedBox>(highlightedCell).decoration
                as BoxDecoration)
            .color;
    final unhighlightedColor =
        (tester.widget<DecoratedBox>(unhighlightedCell).decoration
                as BoxDecoration)
            .color;

    expect(highlightedColor, isNot(unhighlightedColor));
  });

  testWidgets('a wrong paw softly tints both affected squares', (tester) async {
    await tester.pumpWidget(const CatRegionsApp());
    await tester.pumpAndSettle();

    final wrongSquare = find.byKey(const ValueKey('puzzle-cell-0'));
    await tester.tap(wrongSquare);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(wrongSquare);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Mistakes 3/3'), findsOneWidget);
    expect(find.text('Cats 6/6'), findsOneWidget);
    final wrongCell = find.descendant(
      of: find.byKey(const ValueKey('puzzle-cell-0')),
      matching: find.byType(DecoratedBox),
    );
    final unhighlightedCell = find.descendant(
      of: find.byKey(const ValueKey('puzzle-cell-6')),
      matching: find.byType(DecoratedBox),
    );
    final wrongColor =
        (tester.widget<DecoratedBox>(wrongCell).decoration as BoxDecoration)
            .color;
    final unhighlightedColor =
        (tester.widget<DecoratedBox>(unhighlightedCell).decoration
                as BoxDecoration)
            .color;

    expect(wrongColor, isNot(unhighlightedColor));
  });
}
