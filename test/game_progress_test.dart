import 'package:cat_regions/game_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('win streaks accumulate and retain the best streak', () {
    const initial = GameProgress();

    final firstWin = initial.recordWin();
    final secondWin = firstWin.recordWin();
    final broken = secondWin.breakStreak();

    expect(firstWin.currentStreak, 1);
    expect(secondWin.currentStreak, 2);
    expect(secondWin.bestStreak, 2);
    expect(broken.currentStreak, 0);
    expect(broken.bestStreak, 2);
    expect(broken.recordWin().bestStreak, 2);
  });

  test('streaks persist through JSON', () {
    const progress = GameProgress(currentStreak: 3, bestStreak: 7);

    expect(GameProgress.fromJson(progress.toJson()).currentStreak, 3);
    expect(GameProgress.fromJson(progress.toJson()).bestStreak, 7);
  });

  test('abandoning an unstarted board preserves a streak', () {
    const progress = GameProgress(currentStreak: 4, bestStreak: 6);

    expect(progress.abandonPuzzle(started: false).currentStreak, 4);
    expect(progress.abandonPuzzle(started: true).currentStreak, 0);
    expect(progress.abandonPuzzle(started: true).bestStreak, 6);
  });

  test('only the third mistake breaks the streak', () {
    const progress = GameProgress(currentStreak: 3, bestStreak: 5);

    expect(progress.registerMistake(mistakeCount: 1).currentStreak, 3);
    expect(progress.registerMistake(mistakeCount: 2).currentStreak, 3);
    expect(progress.registerMistake(mistakeCount: 3).currentStreak, 0);
    expect(progress.registerMistake(mistakeCount: 3).bestStreak, 5);
  });
}
