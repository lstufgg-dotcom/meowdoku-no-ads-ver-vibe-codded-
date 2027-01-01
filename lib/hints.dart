import 'game_rules.dart';

enum HintRule {
  singlePlacement,
  singleLineRegion,
  confinedRegions,
  impossibleCell,
  reveal,
}

class HintSuggestion {
  const HintSuggestion({
    required this.rule,
    required this.cells,
    required this.correctCells,
    required this.explanation,
  });

  final HintRule rule;
  final Set<int> cells;
  final Set<int> correctCells;
  final String explanation;
}

/// Finds the first applicable rule without considering the player's X marks.
HintSuggestion? findHint(Puzzle puzzle, Set<int> cats) {
  final size = puzzle.size;
  final occupiedRows = List<bool>.filled(size, false);
  final occupiedColumns = List<bool>.filled(size, false);
  final occupiedRegions = List<bool>.filled(size, false);
  for (final cat in cats) {
    occupiedRows[cat ~/ size] = true;
    occupiedColumns[cat % size] = true;
    occupiedRegions[puzzle.regionAt(cat)] = true;
  }

  final possibleCells = <int>[
    for (var cell = 0; cell < size * size; cell++)
      if (!cats.contains(cell) && puzzle.violationFor(cell, cats) == null) cell,
  ];
  final rowCells = List<List<int>>.generate(size, (_) => <int>[]);
  final columnCells = List<List<int>>.generate(size, (_) => <int>[]);
  final regionCells = List<List<int>>.generate(size, (_) => <int>[]);
  for (final cell in possibleCells) {
    rowCells[cell ~/ size].add(cell);
    columnCells[cell % size].add(cell);
    regionCells[puzzle.regionAt(cell)].add(cell);
  }

  for (var row = 0; row < size; row++) {
    if (!occupiedRows[row] && rowCells[row].length == 1) {
      return _placementHint(
        puzzle,
        rowCells[row].single,
        'Row ${row + 1} has only one square that follows the placement rules.',
      );
    }
  }
  for (var column = 0; column < size; column++) {
    if (!occupiedColumns[column] && columnCells[column].length == 1) {
      return _placementHint(
        puzzle,
        columnCells[column].single,
        'Column ${column + 1} has only one square that follows the placement rules.',
      );
    }
  }
  for (var region = 0; region < size; region++) {
    if (!occupiedRegions[region] && regionCells[region].length == 1) {
      return _placementHint(
        puzzle,
        regionCells[region].single,
        'Color region ${region + 1} has only one possible square.',
      );
    }
  }

  for (var region = 0; region < size; region++) {
    if (occupiedRegions[region] || regionCells[region].isEmpty) continue;
    final rows = regionCells[region].map((cell) => cell ~/ size).toSet();
    if (rows.length == 1) {
      final row = rows.single;
      final eliminated = rowCells[row]
          .where((cell) => puzzle.regionAt(cell) != region)
          .toSet();
      if (eliminated.isNotEmpty) {
        return HintSuggestion(
          rule: HintRule.singleLineRegion,
          cells: eliminated,
          correctCells: const {},
          explanation:
              'Region ${region + 1} only fits in row ${row + 1}. '
              'The rest of that row cannot belong to another region.',
        );
      }
    }
    final columns = regionCells[region].map((cell) => cell % size).toSet();
    if (columns.length == 1) {
      final column = columns.single;
      final eliminated = columnCells[column]
          .where((cell) => puzzle.regionAt(cell) != region)
          .toSet();
      if (eliminated.isNotEmpty) {
        return HintSuggestion(
          rule: HintRule.singleLineRegion,
          cells: eliminated,
          correctCells: const {},
          explanation:
              'Region ${region + 1} only fits in column ${column + 1}. '
              'The rest of that column cannot belong to another region.',
        );
      }
    }
  }

  for (var row = 0; row < size; row++) {
    if (occupiedRows[row] || rowCells[row].isEmpty) continue;
    final regionsInRow = rowCells[row].map(puzzle.regionAt).toSet();
    if (regionsInRow.length == 1) {
      final region = regionsInRow.single;
      final eliminated = regionCells[region]
          .where((cell) => cell ~/ size != row)
          .toSet();
      if (eliminated.isNotEmpty) {
        return HintSuggestion(
          rule: HintRule.singleLineRegion,
          cells: eliminated,
          correctCells: const {},
          explanation:
              'Row ${row + 1} can only use color region ${region + 1}. '
              'That region cannot take a paw in another row.',
        );
      }
    }
  }
  for (var column = 0; column < size; column++) {
    if (occupiedColumns[column] || columnCells[column].isEmpty) continue;
    final regionsInColumn = columnCells[column].map(puzzle.regionAt).toSet();
    if (regionsInColumn.length == 1) {
      final region = regionsInColumn.single;
      final eliminated = regionCells[region]
          .where((cell) => cell % size != column)
          .toSet();
      if (eliminated.isNotEmpty) {
        return HintSuggestion(
          rule: HintRule.singleLineRegion,
          cells: eliminated,
          correctCells: const {},
          explanation:
              'Column ${column + 1} can only use color region ${region + 1}. '
              'That region cannot take a paw in another column.',
        );
      }
    }
  }

  final regionRowMasks = List<int>.filled(size, 0);
  final regionColumnMasks = List<int>.filled(size, 0);
  for (var region = 0; region < size; region++) {
    for (final cell in regionCells[region]) {
      regionRowMasks[region] |= 1 << (cell ~/ size);
      regionColumnMasks[region] |= 1 << (cell % size);
    }
  }
  for (var count = 1; count <= size; count++) {
    for (var lineMask = 1; lineMask < 1 << size; lineMask++) {
      if (_bitCount(lineMask) != count) continue;
      final confinedRegions = <int>[
        for (var region = 0; region < size; region++)
          if (!occupiedRegions[region] &&
              regionRowMasks[region] != 0 &&
              regionRowMasks[region] & ~lineMask == 0)
            region,
      ];
      if (confinedRegions.length == count) {
        final excludedRegions = confinedRegions.toSet();
        final eliminated = <int>{
          for (var row = 0; row < size; row++)
            if (lineMask & (1 << row) != 0)
              for (final cell in rowCells[row])
                if (!excludedRegions.contains(puzzle.regionAt(cell))) cell,
        };
        if (eliminated.isNotEmpty) {
          return HintSuggestion(
            rule: HintRule.confinedRegions,
            cells: eliminated,
            correctCells: const {},
            explanation:
                '$count color regions fit only in these $count rows. '
                'Those rows must use those regions.',
          );
        }
      }

      final confinedToColumns = <int>[
        for (var region = 0; region < size; region++)
          if (!occupiedRegions[region] &&
              regionColumnMasks[region] != 0 &&
              regionColumnMasks[region] & ~lineMask == 0)
            region,
      ];
      if (confinedToColumns.length == count) {
        final excludedRegions = confinedToColumns.toSet();
        final eliminated = <int>{
          for (var column = 0; column < size; column++)
            if (lineMask & (1 << column) != 0)
              for (final cell in columnCells[column])
                if (!excludedRegions.contains(puzzle.regionAt(cell))) cell,
        };
        if (eliminated.isNotEmpty) {
          return HintSuggestion(
            rule: HintRule.confinedRegions,
            cells: eliminated,
            correctCells: const {},
            explanation:
                '$count color regions fit only in these $count columns. '
                'Those columns must use those regions.',
          );
        }
      }
    }
  }

  for (final candidate in possibleCells) {
    if (_leavesEveryRequiredUnitAnOption(puzzle, candidate, cats)) continue;
    return HintSuggestion(
      rule: HintRule.impossibleCell,
      cells: {candidate},
      correctCells: const {},
      explanation:
          'Placing a paw here would leave a row, column, or color region '
          'with nowhere to put its paw.',
    );
  }

  for (var row = 0; row < size; row++) {
    if (occupiedRows[row]) continue;
    return _placementHint(
      puzzle,
      puzzle.solutionCellAt(row),
      'No simpler deduction applies. One correct paw belongs in row ${row + 1}.',
      rule: HintRule.reveal,
    );
  }
  return null;
}

bool _leavesEveryRequiredUnitAnOption(
  Puzzle puzzle,
  int candidate,
  Set<int> cats,
) {
  final size = puzzle.size;
  final row = candidate ~/ size;
  final column = candidate % size;
  final region = puzzle.regionAt(candidate);
  final blocked = <int>{};

  for (var cell = 0; cell < size * size; cell++) {
    if (cell == candidate) {
      blocked.add(cell);
      continue;
    }
    final cellRow = cell ~/ size;
    final cellColumn = cell % size;
    if (cellRow == row ||
        cellColumn == column ||
        puzzle.regionAt(cell) == region ||
        ((cellRow - row).abs() <= 1 && (cellColumn - column).abs() <= 1)) {
      blocked.add(cell);
    }
  }

  for (var index = 0; index < size; index++) {
    if (index != row &&
        !cats.any((cat) => cat ~/ size == index) &&
        !_hasPossibleCell(
          puzzle,
          cats,
          blocked,
          (cell) => cell ~/ size == index,
        )) {
      return false;
    }
    if (index != column &&
        !cats.any((cat) => cat % size == index) &&
        !_hasPossibleCell(
          puzzle,
          cats,
          blocked,
          (cell) => cell % size == index,
        )) {
      return false;
    }
    if (index != region &&
        !cats.any((cat) => puzzle.regionAt(cat) == index) &&
        !_hasPossibleCell(
          puzzle,
          cats,
          blocked,
          (cell) => puzzle.regionAt(cell) == index,
        )) {
      return false;
    }
  }
  return true;
}

bool _hasPossibleCell(
  Puzzle puzzle,
  Set<int> cats,
  Set<int> blocked,
  bool Function(int cell) isInUnit,
) {
  for (var cell = 0; cell < puzzle.size * puzzle.size; cell++) {
    if (!blocked.contains(cell) &&
        !cats.contains(cell) &&
        isInUnit(cell) &&
        puzzle.violationFor(cell, cats) == null) {
      return true;
    }
  }
  return false;
}

int _bitCount(int value) {
  var count = 0;
  while (value != 0) {
    value &= value - 1;
    count++;
  }
  return count;
}

HintSuggestion _placementHint(
  Puzzle puzzle,
  int cell,
  String explanation, {
  HintRule rule = HintRule.singlePlacement,
}) {
  final solutionCell = puzzle.solutionCellAt(cell ~/ puzzle.size);
  return HintSuggestion(
    rule: rule,
    cells: {cell},
    correctCells: {solutionCell},
    explanation: explanation,
  );
}
