import 'dart:math';

enum Difficulty {
  easy(6, 'Easy'),
  medium(8, 'Medium'),
  hard(10, 'Hard');

  const Difficulty(this.size, this.label);

  final int size;
  final String label;

  static Difficulty fromSize(int size) =>
      Difficulty.values.firstWhere((difficulty) => difficulty.size == size);
}

enum RuleViolation {
  row('A cat is already in that row.'),
  column('A cat is already in that column.'),
  color('A cat is already in that color region.'),
  touching('Cats cannot touch, even diagonally.');

  const RuleViolation(this.message);

  final String message;
}

class Puzzle {
  Puzzle({
    required this.size,
    required List<int> regionIds,
    required List<int> solution,
  }) : regionIds = List<int>.unmodifiable(regionIds),
       solution = List<int>.unmodifiable(solution) {
    if (size < 1 || regionIds.length != size * size) {
      throw ArgumentError('A puzzle must have exactly size × size regions.');
    }
    if (solution.length != size ||
        solution.any((column) => column < 0 || column >= size)) {
      throw ArgumentError(
        'A puzzle solution must have one valid column per row.',
      );
    }
    if (regionIds.any((region) => region < 0 || region >= size)) {
      throw ArgumentError('Region identifiers must be in the range 0–size.');
    }
  }

  final int size;
  final List<int> regionIds;

  /// The solution's column in each row.
  final List<int> solution;

  int regionAt(int cell) => regionIds[cell];

  int solutionCellAt(int row) => row * size + solution[row];

  Set<int> get solutionCells => {
    for (var row = 0; row < size; row++) solutionCellAt(row),
  };

  RuleViolation? violationFor(int candidate, Set<int> cats) {
    if (candidate < 0 || candidate >= size * size) {
      throw RangeError.range(candidate, 0, size * size - 1, 'candidate');
    }
    final row = candidate ~/ size;
    final column = candidate % size;

    for (final cat in cats) {
      final otherRow = cat ~/ size;
      final otherColumn = cat % size;
      if (otherRow == row) return RuleViolation.row;
      if (otherColumn == column) return RuleViolation.column;
      if (regionAt(cat) == regionAt(candidate)) return RuleViolation.color;
      if ((otherRow - row).abs() <= 1 && (otherColumn - column).abs() <= 1) {
        return RuleViolation.touching;
      }
    }

    return null;
  }

  /// Returns the already-placed cat responsible for a placement violation.
  int? offendingCat(int candidate, Set<int> cats) {
    final row = candidate ~/ size;
    final column = candidate % size;
    for (final cat in cats) {
      if (cat ~/ size == row ||
          cat % size == column ||
          regionAt(cat) == regionAt(candidate) ||
          ((cat ~/ size - row).abs() <= 1 &&
              (cat % size - column).abs() <= 1)) {
        return cat;
      }
    }
    return null;
  }

  bool isSolved(Set<int> cats) {
    if (cats.length != size || !cats.containsAll(solutionCells)) return false;

    final rows = List<int>.filled(size, 0);
    final columns = List<int>.filled(size, 0);
    final regions = List<int>.filled(size, 0);
    final placements = cats.toList();
    for (final cat in placements) {
      if (cat < 0 || cat >= size * size) return false;
      rows[cat ~/ size]++;
      columns[cat % size]++;
      regions[regionAt(cat)]++;
    }
    if (rows.any((count) => count != 1) ||
        columns.any((count) => count != 1) ||
        regions.any((count) => count != 1)) {
      return false;
    }
    for (var first = 0; first < placements.length; first++) {
      for (var second = first + 1; second < placements.length; second++) {
        if ((placements[first] ~/ size - placements[second] ~/ size).abs() <=
                1 &&
            (placements[first] % size - placements[second] % size).abs() <= 1) {
          return false;
        }
      }
    }
    return true;
  }

  Map<String, Object> toJson() => {
    'size': size,
    'regions': regionIds,
    'solution': solution,
  };

  factory Puzzle.fromJson(Map<String, Object?> json) {
    final size = json['size']! as int;
    return Puzzle(
      size: size,
      regionIds: List<int>.from(json['regions']! as List<Object?>),
      solution: List<int>.from(json['solution']! as List<Object?>),
    );
  }
}

/// Creates a random valid starting solution using randomized backtracking.
List<int> createStartingSolution(int size, Random random) {
  final solution = List<int>.filled(size, -1);
  final usedColumns = <int>{};

  bool place(int row) {
    if (row == size) return true;

    final columns = List<int>.generate(size, (column) => column)
      ..shuffle(random);
    for (final column in columns) {
      if (usedColumns.contains(column)) continue;
      if (row > 0 && (solution[row - 1] - column).abs() <= 1) continue;

      solution[row] = column;
      usedColumns.add(column);
      if (place(row + 1)) return true;
      usedColumns.remove(column);
      solution[row] = -1;
    }
    return false;
  }

  if (!place(0)) {
    throw StateError('Could not create a valid cat placement for size $size.');
  }
  return solution;
}

class SolutionSearch {
  const SolutionSearch({
    required this.solutionCount,
    this.alternative,
    this.visitedNodes = 0,
  });

  final int solutionCount;
  final List<int>? alternative;
  final int visitedNodes;

  bool get isUnique => solutionCount == 1;
}

/// Searches row-by-row, stopping once it finds the original and an alternative.
SolutionSearch searchPuzzleSolutions(Puzzle puzzle) {
  if (!puzzle.isSolved(puzzle.solutionCells)) {
    return const SolutionSearch(solutionCount: 0);
  }

  final size = puzzle.size;
  final candidate = List<int>.filled(size, -1);
  final failedStates = <(int, int, int, int, bool)>{};
  List<int>? alternative;
  var visitedNodes = 0;

  bool search(
    int row,
    int columnsMask,
    int regionsMask,
    int previousColumn,
    bool differs,
  ) {
    visitedNodes++;

    if (row == size) {
      if (!differs) return false;
      alternative = List<int>.of(candidate);
      return true;
    }

    final state = (row, columnsMask, regionsMask, previousColumn, differs);
    if (failedStates.contains(state)) return false;

    var foundAlternative = false;
    for (var column = 0; column < size; column++) {
      if (columnsMask & (1 << column) != 0) continue;
      if (row > 0 && (previousColumn - column).abs() <= 1) continue;

      final region = puzzle.regionAt(row * size + column);
      if (regionsMask & (1 << region) != 0) continue;

      candidate[row] = column;
      if (search(
        row + 1,
        columnsMask | (1 << column),
        regionsMask | (1 << region),
        column,
        differs || column != puzzle.solution[row],
      )) {
        foundAlternative = true;
        break;
      }
      candidate[row] = -1;
    }
    if (!foundAlternative) failedStates.add(state);
    return foundAlternative;
  }

  search(0, 0, 0, -2, false);
  return SolutionSearch(
    solutionCount: alternative == null ? 1 : 2,
    alternative: alternative,
    visitedNodes: visitedNodes,
  );
}
