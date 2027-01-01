import 'package:cat_regions/game_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Puzzle placement rules', () {
    final solution = [1, 3, 5, 0, 2, 4];
    final regions = List<int>.generate(36, (cell) => cell % 6)..[14] = 0;
    final puzzle = Puzzle(size: 6, regionIds: regions, solution: solution);

    test('rejects a second cat in the same row', () {
      expect(puzzle.violationFor(8, {7}), RuleViolation.row);
    });

    test('rejects a second cat in the same column', () {
      expect(puzzle.violationFor(7, {1}), RuleViolation.column);
    });

    test('rejects a second cat in the same color region', () {
      expect(puzzle.violationFor(14, {6}), RuleViolation.color);
    });

    test('rejects cats touching diagonally', () {
      expect(puzzle.violationFor(14, {7}), RuleViolation.touching);
    });

    test('accepts a legal placement', () {
      expect(puzzle.violationFor(17, {1}), isNull);
    });

    test('recognizes only the complete generated solution', () {
      final cats = <int>{
        for (var row = 0; row < puzzle.size; row++)
          row * puzzle.size + solution[row],
      };

      expect(puzzle.isSolved(cats), isTrue);
      expect(puzzle.isSolved({1, 9, 17, 18, 26}), isFalse);
    });

    test('does not report a puzzle with an invalid original as unique', () {
      final invalidPuzzle = Puzzle(
        size: 6,
        regionIds: List<int>.generate(36, (cell) => cell % 6),
        solution: [1, 1, 5, 0, 2, 4],
      );

      expect(searchPuzzleSolutions(invalidPuzzle).solutionCount, 0);
    });
  });
}
