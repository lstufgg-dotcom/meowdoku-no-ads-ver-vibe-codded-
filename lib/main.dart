import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cat_regions/game_progress.dart';
import 'package:cat_regions/game_rules.dart';
import 'package:cat_regions/hints.dart';
import 'package:cat_regions/puzzle_generator.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const CatRegionsApp());
}

class CatRegionsApp extends StatelessWidget {
  const CatRegionsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cat Regions',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: _ink, surface: _paper),
        scaffoldBackgroundColor: _paper,
      ),
      home: const GameScreen(),
    );
  }
}

const _ink = Color(0xFF26372F);
const _mutedInk = Color(0xFF737B70);
const _paper = Color(0xFFFAF8F1);
const _card = Color(0xFFFFFEFA);
const _edgeInk = Color(0xFF59665A);
const _errorColor = Color(0xFFAE554B);
const _palette = <Color>[
  Color(0xFFE8C6AE),
  Color(0xFFD7B8C2),
  Color(0xFFCCD3AD),
  Color(0xFFBBCED0),
  Color(0xFFD5C7A3),
  Color(0xFFC5BED8),
  Color(0xFFE0D2B7),
  Color(0xFFB9C9B1),
  Color(0xFFE3BDA8),
  Color(0xFFC3CCD9),
];

enum GameMode { paw, noCatX, autoX }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  static const _gameKey = 'cat_regions.current_game.v2';
  static const _progressKey = 'cat_regions.progress.v2';

  SharedPreferences? _preferences;
  Puzzle? _puzzle;
  GameProgress _progress = const GameProgress();
  Difficulty _difficulty = Difficulty.easy;
  GameMode _mode = GameMode.paw;
  Set<int> _cats = {};
  Set<int> _noCats = {};
  Map<int, int> _conflicts = {};
  Set<int> _hintCells = {};
  final List<_BoardSnapshot> _history = [];
  String? _message;
  int _mistakes = 0;
  bool _loading = true;
  bool _started = false;
  bool _showSolution = false;
  bool _won = false;

  Puzzle get _currentPuzzle => _puzzle!;

  @override
  void initState() {
    super.initState();
    _restoreGame();
  }

  Future<void> _restoreGame() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedProgress = preferences.getString(_progressKey);
      final savedGame = preferences.getString(_gameKey);
      final progress = savedProgress == null
          ? const GameProgress()
          : GameProgress.fromJson(
              Map<String, Object?>.from(
                jsonDecode(savedProgress) as Map<Object?, Object?>,
              ),
            );
      Puzzle? puzzle;
      Set<int> cats = {};
      Set<int> noCats = {};
      var difficulty = Difficulty.easy;
      var mistakes = 0;
      var started = false;
      var showSolution = false;

      if (savedGame != null) {
        final json = Map<String, Object?>.from(
          jsonDecode(savedGame) as Map<Object?, Object?>,
        );
        puzzle = Puzzle.fromJson(
          Map<String, Object?>.from(json['puzzle']! as Map<Object?, Object?>),
        );
        difficulty = Difficulty.fromSize(puzzle.size);
        cats = Set<int>.from(json['cats']! as List<Object?>);
        noCats = Set<int>.from(json['noCats']! as List<Object?>);
        mistakes = json['mistakes']! as int;
        started = json['started']! as bool;
        showSolution = json['showSolution']! as bool;
        if (cats.any(
              (cell) => cell < 0 || cell >= puzzle!.size * puzzle.size,
            ) ||
            noCats.any(
              (cell) => cell < 0 || cell >= puzzle!.size * puzzle.size,
            ) ||
            mistakes < 0 ||
            mistakes > 3) {
          throw const FormatException('The saved game has invalid board data.');
        }
      } else {
        puzzle = await compute(
          generatePuzzle,
          PuzzleGenerationRequest(
            size: difficulty.size,
            seed: Random().nextInt(0x7fffffff),
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _preferences = preferences;
        _progress = progress;
        _puzzle = puzzle;
        _difficulty = difficulty;
        _cats = showSolution ? Set<int>.of(puzzle!.solutionCells) : cats;
        _noCats = noCats;
        _mistakes = mistakes;
        _started = started;
        _showSolution = showSolution;
        _won = false;
        _loading = false;
      });
    } on Exception catch (error) {
      _showLoadError(error);
    } on TypeError catch (error) {
      _showLoadError(error);
    }
  }

  void _showLoadError(Object error) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _message = 'Could not restore the saved game: $error';
    });
  }

  Future<void> _saveGame() async {
    final preferences = _preferences;
    final puzzle = _puzzle;
    if (preferences == null || puzzle == null) return;

    try {
      if (_won || _showSolution) {
        await preferences.remove(_gameKey);
        return;
      }
      await preferences.setString(
        _gameKey,
        jsonEncode({
          'puzzle': puzzle.toJson(),
          'cats': _cats.toList(),
          'noCats': _noCats.toList(),
          'mistakes': _mistakes,
          'started': _started,
          'showSolution': _showSolution,
        }),
      );
    } on Exception catch (error) {
      if (mounted) _showStorageError(error);
    }
  }

  Future<void> _saveProgress() async {
    try {
      await _preferences?.setString(
        _progressKey,
        jsonEncode(_progress.toJson()),
      );
    } on Exception catch (error) {
      if (mounted) _showStorageError(error);
    }
  }

  void _showStorageError(Object error) {
    setState(() => _message = 'Could not save game progress: $error');
  }

  Set<int> get _displayedCats =>
      _showSolution ? _currentPuzzle.solutionCells : _cats;

  void _remember() {
    _history.add(
      _BoardSnapshot(
        cats: Set<int>.of(_cats),
        noCats: Set<int>.of(_noCats),
        conflicts: Map<int, int>.of(_conflicts),
        hintCells: Set<int>.of(_hintCells),
        message: _message,
      ),
    );
  }

  void _handleSingleTap(int cell) {
    if (_loading || _showSolution || _won) return;
    if (_noCats.contains(cell)) {
      _removeNoCat(cell);
      return;
    }
    _markNoCat(cell);
  }

  void _handleDoubleTap(int cell) {
    if (_loading || _showSolution || _won) return;

    if (_cats.contains(cell)) {
      setState(() {
        _remember();
        _cats.remove(cell);
        _conflicts.remove(cell);
        _message = null;
        _started = true;
      });
      unawaited(_saveGame());
      return;
    }

    setState(() {
      _remember();
      _started = true;
      _hintCells = {};

      if (!_currentPuzzle.solutionCells.contains(cell)) {
        _noCats.add(cell);
        final violation = _currentPuzzle.violationFor(cell, _cats);
        _conflicts[cell] =
            _currentPuzzle.offendingCat(cell, _cats) ??
            _currentPuzzle.solutionCellAt(cell ~/ _currentPuzzle.size);
        _mistakes++;
        final row = cell ~/ _currentPuzzle.size;
        final correctCell = _currentPuzzle.solutionCellAt(row);
        final correctColumn = correctCell % _currentPuzzle.size + 1;
        final explanation =
            violation?.message ??
            'That square is not in the puzzle’s solution.';
        _message =
            'Not quite. $explanation The paw for row ${row + 1} '
            'belongs in column $correctColumn. Mistakes $_mistakes/3.';
        if (_mistakes >= 3) {
          _showSolution = true;
          _progress = _progress.registerMistake(mistakeCount: _mistakes);
          _message =
              'Three mistakes. Your streak ended. The solution is shown.';
        }
        return;
      }

      _cats.add(cell);
      _noCats.remove(cell);
      _conflicts.remove(cell);
      _noCats.addAll(_neighboringCells(_currentPuzzle, cell));
      _message = null;
      if (_currentPuzzle.isSolved(_cats)) {
        _won = true;
        _progress = _progress.recordWin();
        _message = 'Puzzle solved! Your streak is ${_progress.currentStreak}.';
      }
    });
    unawaited(_saveGame());
    unawaited(_saveProgress());
  }

  void _markNoCat(int cell) {
    if (_loading || _showSolution || _won) return;
    if (_cats.contains(cell) || _noCats.contains(cell)) return;
    setState(() {
      _remember();
      _noCats.add(cell);
      _conflicts.remove(cell);
      _hintCells = {};
      _message = null;
      _started = true;
    });
    unawaited(_saveGame());
  }

  void _removeNoCat(int cell) {
    if (_loading || _showSolution || _won || !_noCats.contains(cell)) return;
    setState(() {
      _remember();
      _noCats.remove(cell);
      _conflicts.removeWhere(
        (candidate, other) => candidate == cell || other == cell,
      );
      _hintCells.remove(cell);
      _message = 'X mark removed.';
    });
    unawaited(_saveGame());
  }

  Set<int> _neighboringCells(Puzzle puzzle, int cell) {
    final row = cell ~/ puzzle.size;
    final column = cell % puzzle.size;
    return {
      for (
        var neighborRow = max(0, row - 1);
        neighborRow <= min(puzzle.size - 1, row + 1);
        neighborRow++
      )
        for (
          var neighborColumn = max(0, column - 1);
          neighborColumn <= min(puzzle.size - 1, column + 1);
          neighborColumn++
        )
          if (neighborRow != row || neighborColumn != column)
            neighborRow * puzzle.size + neighborColumn,
    };
  }

  void _paintDraggedCell(Offset position, double cellSide) {
    final size = _currentPuzzle.size;
    final column = (position.dx / cellSide).floor();
    final row = (position.dy / cellSide).floor();
    if (row >= 0 && row < size && column >= 0 && column < size) {
      _markNoCat(row * size + column);
    }
  }

  void _undo() {
    if (_history.isEmpty || _showSolution || _won) return;
    setState(() {
      final snapshot = _history.removeLast();
      _cats = snapshot.cats;
      _noCats = snapshot.noCats;
      _conflicts = snapshot.conflicts;
      _hintCells = snapshot.hintCells;
      _message = snapshot.message;
    });
    unawaited(_saveGame());
  }

  void _setMode(GameMode mode) {
    if (mode == GameMode.autoX) {
      _applyAutoX();
      return;
    }
    setState(() {
      _mode = mode;
      _message = mode == GameMode.paw
          ? 'Click a square to mark X; click X to erase it. '
                'Double-click a correct square to place a paw.'
          : 'Tap or drag to mark X. Click an X to erase it.';
    });
  }

  void _applyAutoX() {
    if (_showSolution || _won) return;
    final puzzle = _currentPuzzle;
    final eliminated = <int>{};
    for (var cell = 0; cell < puzzle.size * puzzle.size; cell++) {
      if (_cats.contains(cell) || _noCats.contains(cell)) continue;
      if (puzzle.violationFor(cell, _cats) != null) eliminated.add(cell);
    }
    setState(() {
      if (eliminated.isNotEmpty) {
        _remember();
        _noCats.addAll(eliminated);
        _started = true;
      }
      _mode = GameMode.noCatX;
      _message = eliminated.isEmpty
          ? 'There are no more automatic X marks to add.'
          : 'Marked ${eliminated.length} squares ruled out by placed paws.';
    });
    unawaited(_saveGame());
  }

  void _showHint() {
    if (_showSolution || _won) return;
    final puzzle = _currentPuzzle;
    setState(() {
      _started = true;
      _conflicts = {};
      final crossedOutCorrectPaws = puzzle.solutionCells
          .difference(_cats)
          .intersection(_noCats);
      if (crossedOutCorrectPaws.isNotEmpty) {
        _hintCells = crossedOutCorrectPaws;
        _message =
            'You marked a correct paw with X. Review the highlighted '
            'square${crossedOutCorrectPaws.length == 1 ? '' : 's'} first.';
        return;
      }

      final hint = findHint(puzzle, _cats);
      if (hint == null) {
        _hintCells = {};
        _message = 'No further hint is available.';
        return;
      }
      _hintCells = hint.cells;
      _message = hint.explanation;
    });
    unawaited(_saveGame());
  }

  Future<bool> _confirmAbandon(String action) async {
    if (!_started || _won || _showSolution) return true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this puzzle?'),
        content: const Text(
          'Your current puzzle will be abandoned, and your current streak '
          'will reset. Your best streak is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep playing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _newPuzzle({Difficulty? difficulty}) async {
    final target = difficulty ?? _difficulty;
    final confirmed = await _confirmAbandon('Start new puzzle');
    if (!confirmed || !mounted) return;
    _progress = _progress.abandonPuzzle(
      started: _started && !_won && !_showSolution,
    );
    if (_started && !_won && !_showSolution) {
      await _saveProgress();
    }

    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final puzzle = await compute(
        generatePuzzle,
        PuzzleGenerationRequest(
          size: target.size,
          seed: Random().nextInt(0x7fffffff),
        ),
      );
      if (!mounted) return;
      setState(() {
        _puzzle = puzzle;
        _difficulty = target;
        _cats = {};
        _noCats = {};
        _conflicts = {};
        _hintCells = {};
        _history.clear();
        _mode = GameMode.paw;
        _mistakes = 0;
        _started = false;
        _showSolution = false;
        _won = false;
        _loading = false;
        _message = 'A fresh ${target.label.toLowerCase()} puzzle is ready.';
      });
      await _saveGame();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = 'Could not generate a new puzzle: $error';
      });
    }
  }

  Future<void> _resetBoard() async {
    final confirmed = await _confirmAbandon('Reset board');
    if (!confirmed || !mounted) return;
    _progress = _progress.abandonPuzzle(
      started: _started && !_won && !_showSolution,
    );
    if (_started && !_won && !_showSolution) {
      await _saveProgress();
    }
    setState(() {
      _cats = {};
      _noCats = {};
      _conflicts = {};
      _hintCells = {};
      _history.clear();
      _mistakes = 0;
      _started = false;
      _showSolution = false;
      _won = false;
      _mode = GameMode.paw;
      _message = 'Board reset. This is the same puzzle.';
    });
    unawaited(_saveGame());
  }

  Future<void> _changeDifficulty(Difficulty? difficulty) async {
    if (difficulty == null || difficulty == _difficulty) return;
    await _newPuzzle(difficulty: difficulty);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _puzzle == null) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: _ink),
              SizedBox(height: 18),
              Text('Preparing a one-of-a-kind puzzle…'),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 12),
                  _buildTopStrip(),
                  const SizedBox(height: 15),
                  Text(
                    'A little logic.\nA lot of paws.',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: _ink,
                      fontWeight: FontWeight.w800,
                      height: 1.03,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildRules(),
                  const SizedBox(height: 12),
                  _buildProgressSummary(),
                  const SizedBox(height: 7),
                  _buildBoard(),
                  const SizedBox(height: 9),
                  _buildGameMessage(),
                  const SizedBox(height: 9),
                  _buildControls(),
                  const SizedBox(height: 8),
                  _buildGameActions(),
                  const SizedBox(height: 4),
                  _buildHowToPlay(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 35,
          height: 35,
          decoration: BoxDecoration(
            color: _ink,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.pets_rounded, color: _paper, size: 20),
        ),
        const SizedBox(width: 9),
        Text(
          'CAT REGIONS',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: _ink,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const Spacer(),
        _streakBadge('NOW', _progress.currentStreak),
        const SizedBox(width: 8),
        _streakBadge('BEST', _progress.bestStreak),
      ],
    );
  }

  Widget _streakBadge(String label, int value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: _card.withValues(alpha: .82),
        border: Border.all(color: const Color(0xFFDCD8C9)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$label  $value',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: _ink,
          fontWeight: FontWeight.w800,
          letterSpacing: .5,
        ),
      ),
    );
  }

  Widget _buildTopStrip() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _card.withValues(alpha: .88),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFDEDACD)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<Difficulty>(
              value: _difficulty,
              borderRadius: BorderRadius.circular(12),
              isDense: true,
              icon: const Icon(Icons.expand_more_rounded, color: _ink),
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: _ink, fontWeight: FontWeight.w700),
              items: Difficulty.values
                  .map(
                    (difficulty) => DropdownMenuItem(
                      value: difficulty,
                      child: Text(
                        '${difficulty.label} · ${difficulty.size}×'
                        '${difficulty.size}',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: _showSolution || _won ? null : _changeDifficulty,
            ),
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xFFECEBDD),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            _showSolution ? 'SOLUTION' : 'PRACTICE',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: _ink,
              fontWeight: FontWeight.w800,
              letterSpacing: .9,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRules() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        _RuleLine('Place 1 paw in every row, column, and color block.'),
        _RuleLine('Paws can’t touch — not even diagonally.'),
        _RuleLine('Use X to block spaces you’ve ruled out.'),
      ],
    );
  }

  Widget _buildProgressSummary() {
    return Row(
      children: [
        Text(
          'Cats ${_displayedCats.length}/${_currentPuzzle.size}',
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: _ink, fontWeight: FontWeight.w700),
        ),
        const Spacer(),
        Text(
          '${_currentPuzzle.size} color regions',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: _mutedInk, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildBoard() {
    final puzzle = _currentPuzzle;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth;
        const inset = 2.0;
        final cellSide = (side - inset * 2) / puzzle.size;
        return Container(
          width: side,
          height: side,
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: _card,
            border: Border.all(color: _edgeInk, width: inset),
            borderRadius: BorderRadius.circular(6),
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (details) =>
                _paintDraggedCell(details.localPosition, cellSide),
            onPanUpdate: (details) =>
                _paintDraggedCell(details.localPosition, cellSide),
            child: Stack(
              fit: StackFit.expand,
              children: [
                GridView.builder(
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: puzzle.size,
                  ),
                  itemCount: puzzle.size * puzzle.size,
                  itemBuilder: (context, cell) => _buildCell(cell, cellSide),
                ),
                IgnorePointer(
                  child: CustomPaint(
                    painter: _RegionBorderPainter(
                      size: puzzle.size,
                      regions: puzzle.regionIds,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCell(int cell, double cellSide) {
    final puzzle = _currentPuzzle;
    final size = puzzle.size;
    final row = cell ~/ size;
    final column = cell % size;
    final region = puzzle.regionAt(cell);
    final hasCat = _displayedCats.contains(cell);
    final hasX = _noCats.contains(cell);
    final isConflict =
        _conflicts.containsKey(cell) || _conflicts.containsValue(cell);
    final background = isConflict
        ? Color.alphaBlend(const Color(0x44AE554B), _palette[region])
        : _hintCells.contains(cell)
        ? Color.alphaBlend(const Color(0x556F986C), _palette[region])
        : _palette[region];

    return Semantics(
      button: true,
      label:
          'Row ${row + 1}, column ${column + 1}, color region '
          '${region + 1}${hasCat ? ', paw' : ''}${hasX ? ', X' : ''}',
      child: GestureDetector(
        key: ValueKey('puzzle-cell-$cell'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _handleSingleTap(cell),
        onDoubleTap: () => _handleDoubleTap(cell),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            border: Border.all(color: const Color(0x54FFFCF2), width: .8),
          ),
          child: Center(
            child: hasCat
                ? const Icon(Icons.pets_rounded, color: _ink, size: 24)
                : hasX
                ? Icon(
                    Icons.close_rounded,
                    color: _ink,
                    size: (cellSide * .48).clamp(19.0, 28.0).toDouble(),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }

  Widget _buildGameMessage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _message ??
              'Click a square to mark X; click X to erase it. '
                  'Double-click to place a paw.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: _message?.contains('Not quite') == true
                ? _errorColor
                : _mutedInk,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Spacer(),
            Text(
              'Mistakes $_mistakes/3',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: _mistakes > 0 ? _errorColor : _ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildControls() {
    final selectedMode = _mode == GameMode.paw ? GameMode.paw : GameMode.noCatX;
    return Row(
      children: [
        Expanded(
          child: SegmentedButton<GameMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: GameMode.paw,
                icon: Icon(Icons.pets_rounded, size: 15),
                label: Text('Paw'),
              ),
              ButtonSegment(
                value: GameMode.noCatX,
                icon: Icon(Icons.close_rounded, size: 15),
                label: Text('No-Cat X'),
              ),
              ButtonSegment(
                value: GameMode.autoX,
                icon: Icon(Icons.auto_awesome_outlined, size: 15),
                label: Text('Auto-X'),
              ),
            ],
            selected: {selectedMode},
            onSelectionChanged: _showSolution || _won
                ? null
                : (selection) => _setMode(selection.first),
          ),
        ),
        const SizedBox(width: 7),
        IconButton.outlined(
          tooltip: 'Undo. Mistakes are not undone.',
          onPressed: _history.isEmpty || _showSolution || _won ? null : _undo,
          icon: const Icon(Icons.undo_rounded),
          style: IconButton.styleFrom(foregroundColor: _ink),
        ),
      ],
    );
  }

  Widget _buildGameActions() {
    return Row(
      children: [
        TextButton.icon(
          onPressed: _showSolution || _won ? null : _showHint,
          icon: const Icon(Icons.lightbulb_outline_rounded, size: 17),
          label: const Text('Hint'),
          style: TextButton.styleFrom(foregroundColor: _ink),
        ),
        TextButton.icon(
          onPressed: _showSolution || _won ? null : _resetBoard,
          icon: const Icon(Icons.refresh_rounded, size: 17),
          label: const Text('Reset board'),
          style: TextButton.styleFrom(foregroundColor: _mutedInk),
        ),
        const Spacer(),
        FilledButton.tonalIcon(
          onPressed: _newPuzzle,
          icon: const Icon(Icons.shuffle_rounded, size: 17),
          label: const Text('New puzzle'),
          style: FilledButton.styleFrom(
            foregroundColor: _ink,
            backgroundColor: const Color(0xFFE5E5D8),
          ),
        ),
      ],
    );
  }

  Widget _buildHowToPlay() {
    return Theme(
      data: Theme.of(context)
          .copyWith(dividerColor: Colors.transparent, visualDensity: .compact),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 2),
        childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        title: Text(
          'How to play',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: _ink),
        ),
        children: const [
          _HelpParagraph(
            'Rows & columns: each horizontal and vertical line gets exactly '
            'one paw.',
          ),
          _HelpParagraph(
            'Color blocks: every colored shape gets one paw, regardless of size.',
          ),
          _HelpParagraph(
            'No-touch buffer: after placing a paw, mark all 8 surrounding '
            'squares (including diagonals) with X.',
          ),
          _HelpParagraph(
            'Fast deductions: when a row, column, or region has its paw, X '
            'out the rest. If a color block only fits in one row or column, '
            'X out the rest of that line outside the block.',
          ),
          _HelpParagraph(
            'Controls: tap or drag in X mode; double-click a correct square '
            'to place a paw. Use Undo before Reset.',
          ),
        ],
      ),
    );
  }
}

class _BoardSnapshot {
  const _BoardSnapshot({
    required this.cats,
    required this.noCats,
    required this.conflicts,
    required this.hintCells,
    required this.message,
  });

  final Set<int> cats;
  final Set<int> noCats;
  final Map<int, int> conflicts;
  final Set<int> hintCells;
  final String? message;
}

class _RuleLine extends StatelessWidget {
  const _RuleLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        const Icon(Icons.circle, size: 5, color: _ink),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: _mutedInk),
          ),
        ),
      ],
    ),
  );
}

class _HelpParagraph extends StatelessWidget {
  const _HelpParagraph(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: _mutedInk, height: 1.4),
      ),
    ),
  );
}

class _RegionBorderPainter extends CustomPainter {
  const _RegionBorderPainter({required this.size, required this.regions});

  final int size;
  final List<int> regions;

  @override
  void paint(Canvas canvas, Size boardSize) {
    final cellWidth = boardSize.width / size;
    final cellHeight = boardSize.height / size;
    final border = Paint()
      ..color = _edgeInk
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.butt;

    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final index = row * size + column;
        if (row > 0 && regions[index] != regions[index - size]) {
          final y = row * cellHeight;
          final left = column * cellWidth;
          canvas.drawLine(Offset(left, y), Offset(left + cellWidth, y), border);
        }
        if (column > 0 && regions[index] != regions[index - 1]) {
          final x = column * cellWidth;
          final top = row * cellHeight;
          canvas.drawLine(Offset(x, top), Offset(x, top + cellHeight), border);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RegionBorderPainter oldDelegate) =>
      size != oldDelegate.size || !listEquals(regions, oldDelegate.regions);
}
