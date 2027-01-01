import 'dart:math';

import 'package:cat_regions/game_rules.dart';
import 'package:cat_regions/puzzle_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final difficulty in Difficulty.values) {
    test('generates 100 unique, connected ${difficulty.label} puzzles', () {
      final random = Random(4900 + difficulty.size);
      for (var index = 0; index < 100; index++) {
        final puzzle = generatePuzzle(
          PuzzleGenerationRequest(
            size: difficulty.size,
            seed: random.nextInt(0x7fffffff),
          ),
        );

        expect(puzzle.size, difficulty.size);
        expect(puzzle.regionIds.toSet(), hasLength(difficulty.size));
        expect(puzzle.isSolved(puzzle.solutionCells), isTrue);
        expect(regionsAreConnected(puzzle), isTrue);
        expect(searchPuzzleSolutions(puzzle).solutionCount, 1);
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  test('rejects unsupported puzzle sizes', () {
    expect(
      () => generatePuzzle(const PuzzleGenerationRequest(size: 12)),
      throwsArgumentError,
    );
  });
}
