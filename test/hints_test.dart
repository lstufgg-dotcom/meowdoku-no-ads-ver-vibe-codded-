import 'package:cat_regions/game_rules.dart';
import 'package:cat_regions/hints.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = 6;
const _solution = [1, 3, 5, 0, 2, 4];

void main() {
  test('hints when a color region has only one square left', () {
    final regions = List<int>.filled(_size * _size, 1);
    for (var row = 0; row < _size; row++) {
      regions[row * _size + _solution[row]] = row;
    }
    final puzzle = Puzzle(size: _size, regionIds: regions, solution: _solution);

    final hint = findHint(puzzle, {});

    expect(hint?.rule, HintRule.singlePlacement);
    expect(hint?.cells, {1});
  });

  test('hints when a color region is confined to one row', () {
    final regions = List<int>.generate(_size * _size, (cell) {
      final row = cell ~/ _size;
      final column = cell % _size;
      if (row == 0) return column <= 1 ? 0 : column - 1;
      return (column + row) % (_size - 1) + 1;
    });
    final puzzle = Puzzle(size: _size, regionIds: regions, solution: _solution);

    final hint = findHint(puzzle, {});

    expect(hint?.rule, HintRule.singleLineRegion);
    expect(hint?.cells, isNotEmpty);
  });

  test('hints when two colors fit only in two rows', () {
    final regions = List<int>.generate(_size * _size, (cell) {
      final row = cell ~/ _size;
      final column = cell % _size;
      if (row == 0) return column;
      if (row == 1) return (column + 1) % _size;
      return 2 + (row - 2 + column) % (_size - 2);
    });
    final puzzle = Puzzle(size: _size, regionIds: regions, solution: _solution);

    final hint = findHint(puzzle, {});

    expect(hint?.rule, HintRule.confinedRegions);
    expect(hint?.cells, isNotEmpty);
  });

  test('hints when a square would strand a row, column, or color', () {
    final regions = [
      1, 0, 1, 2, 4, 2, //
      0, 3, 5, 1, 0, 0, //
      0, 4, 0, 2, 4, 2, //
      3, 1, 0, 0, 0, 2, //
      1, 4, 4, 2, 4, 2, //
      3, 5, 5, 1, 5, 3,
    ];
    final puzzle = Puzzle(size: _size, regionIds: regions, solution: _solution);

    final hint = findHint(puzzle, {18});

    expect(hint?.rule, HintRule.impossibleCell);
    expect(hint?.cells, {3});
  });
}
