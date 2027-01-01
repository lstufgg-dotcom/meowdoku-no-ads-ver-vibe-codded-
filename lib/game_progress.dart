class GameProgress {
  const GameProgress({this.currentStreak = 0, this.bestStreak = 0});

  final int currentStreak;
  final int bestStreak;

  GameProgress recordWin() {
    final nextStreak = currentStreak + 1;
    return GameProgress(
      currentStreak: nextStreak,
      bestStreak: nextStreak > bestStreak ? nextStreak : bestStreak,
    );
  }

  GameProgress breakStreak() => GameProgress(bestStreak: bestStreak);

  GameProgress abandonPuzzle({required bool started}) =>
      started ? breakStreak() : this;

  GameProgress registerMistake({required int mistakeCount}) =>
      mistakeCount >= 3 ? breakStreak() : this;

  Map<String, Object> toJson() => {
    'current': currentStreak,
    'best': bestStreak,
  };

  factory GameProgress.fromJson(Map<String, Object?> json) => GameProgress(
    currentStreak: json['current']! as int,
    bestStreak: json['best']! as int,
  );
}
