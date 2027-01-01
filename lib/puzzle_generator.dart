import 'dart:math';

import 'game_rules.dart';

class PuzzleGenerationRequest {
  const PuzzleGenerationRequest({required this.size, this.seed = 0});

  final int size;
  final int seed;
}

/// Isolate entry point for Flutter's `compute`.
Puzzle generatePuzzle(PuzzleGenerationRequest request) {
  if (request.size < 6 || request.size > 10 || request.size.isOdd) {
    throw ArgumentError.value(
      request.size,
      'size',
      'Puzzle size must be an even number from 6 through 10.',
    );
  }

  final random = Random(request.seed);
  var failedRepairs = 0;

  while (true) {
    final solution = createStartingSolution(request.size, random);
    final regions = _growConnectedRegions(request.size, solution, random);
    var repairCount = 0;

    while (failedRepairs < 200 && repairCount < 200) {
      final puzzle = Puzzle(
        size: request.size,
        regionIds: regions,
        solution: solution,
      );
      final search = searchPuzzleSolutions(puzzle);
      if (search.isUnique) return puzzle;

      final alternative = search.alternative;
      if (alternative == null) {
        throw StateError('A generated puzzle has no valid solution.');
      }

      final repair = _chooseRepair(puzzle, alternative, random);
      if (repair == null) {
        failedRepairs++;
        break;
      }

      regions[repair.$1] = repair.$2;
      repairCount++;
    }

    failedRepairs = 0;
  }
}

List<int> _growConnectedRegions(int size, List<int> solution, Random random) {
  final regions = List<int>.filled(size * size, -1);
  final frontier = <(int, int)>[];

  for (var row = 0; row < size; row++) {
    final seed = row * size + solution[row];
    regions[seed] = row;
    _addFrontier(size, regions, frontier, seed, row);
  }

  while (frontier.isNotEmpty) {
    final index = random.nextInt(frontier.length);
    final (cell, region) = frontier.removeAt(index);
    if (regions[cell] != -1) continue;

    regions[cell] = region;
    _addFrontier(size, regions, frontier, cell, region);
  }

  if (regions.any((region) => region == -1)) {
    throw StateError('Region growth did not cover the board.');
  }
  return regions;
}

void _addFrontier(
  int size,
  List<int> regions,
  List<(int, int)> frontier,
  int cell,
  int region,
) {
  final row = cell ~/ size;
  final column = cell % size;
  if (row > 0 && regions[cell - size] == -1) {
    frontier.add((cell - size, region));
  }
  if (column + 1 < size && regions[cell + 1] == -1) {
    frontier.add((cell + 1, region));
  }
  if (row + 1 < size && regions[cell + size] == -1) {
    frontier.add((cell + size, region));
  }
  if (column > 0 && regions[cell - 1] == -1) {
    frontier.add((cell - 1, region));
  }
}

(int, int)? _chooseRepair(Puzzle puzzle, List<int> alternative, Random random) {
  final size = puzzle.size;
  final repairOptions = <(int, int)>[];

  for (var row = 0; row < size; row++) {
    if (alternative[row] == puzzle.solution[row]) continue;

    final cell = row * size + alternative[row];
    final oldRegion = puzzle.regionAt(cell);
    final newRegions = <int>{};
    final boardRow = cell ~/ size;
    final column = cell % size;
    if (boardRow > 0) newRegions.add(puzzle.regionAt(cell - size));
    if (column + 1 < size) newRegions.add(puzzle.regionAt(cell + 1));
    if (boardRow + 1 < size) newRegions.add(puzzle.regionAt(cell + size));
    if (column > 0) newRegions.add(puzzle.regionAt(cell - 1));
    newRegions.remove(oldRegion);

    if (!_regionStaysConnectedAfterRemoval(puzzle, cell, oldRegion)) {
      continue;
    }
    for (final newRegion in newRegions) {
      repairOptions.add((cell, newRegion));
    }
  }

  if (repairOptions.isEmpty) return null;
  return repairOptions[random.nextInt(repairOptions.length)];
}

bool _regionStaysConnectedAfterRemoval(
  Puzzle puzzle,
  int excludedCell,
  int region,
) {
  final cells = <int>[
    for (var cell = 0; cell < puzzle.size * puzzle.size; cell++)
      if (cell != excludedCell && puzzle.regionAt(cell) == region) cell,
  ];
  if (cells.isEmpty) return false;

  final visited = {cells.first};
  final queue = <int>[cells.first];
  for (var index = 0; index < queue.length; index++) {
    final cell = queue[index];
    final row = cell ~/ puzzle.size;
    final column = cell % puzzle.size;
    final neighbors = <int>[
      if (row > 0) cell - puzzle.size,
      if (column + 1 < puzzle.size) cell + 1,
      if (row + 1 < puzzle.size) cell + puzzle.size,
      if (column > 0) cell - 1,
    ];
    for (final neighbor in neighbors) {
      if (neighbor == excludedCell ||
          puzzle.regionAt(neighbor) != region ||
          !visited.add(neighbor)) {
        continue;
      }
      queue.add(neighbor);
    }
  }

  return visited.length == cells.length;
}

/// Returns whether every color shape is a single orthogonally connected area.
bool regionsAreConnected(Puzzle puzzle) {
  for (var region = 0; region < puzzle.size; region++) {
    final cells = <int>[
      for (var cell = 0; cell < puzzle.size * puzzle.size; cell++)
        if (puzzle.regionAt(cell) == region) cell,
    ];
    if (cells.isEmpty) return false;

    final visited = {cells.first};
    final queue = <int>[cells.first];
    for (var index = 0; index < queue.length; index++) {
      final cell = queue[index];
      final row = cell ~/ puzzle.size;
      final column = cell % puzzle.size;
      final neighbors = <int>[
        if (row > 0) cell - puzzle.size,
        if (column + 1 < puzzle.size) cell + 1,
        if (row + 1 < puzzle.size) cell + puzzle.size,
        if (column > 0) cell - 1,
      ];
      for (final neighbor in neighbors) {
        if (puzzle.regionAt(neighbor) == region && visited.add(neighbor)) {
          queue.add(neighbor);
        }
      }
    }
    if (visited.length != cells.length) return false;
  }
  return true;
}
