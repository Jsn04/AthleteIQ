import 'package:athleteiq/features/athlete/data/plain_words.dart';
import 'package:athleteiq/features/athlete/presentation/widgets/athlete_cards.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tired = {'sleep': 3, 'energy': 6, 'soreness': 8, 'mood': 7};
  const fine = {'sleep': 8, 'energy': 7, 'soreness': 2, 'mood': 8};

  test('a check-in reads as a sentence to each person', () {
    expect(
      plainSummary(tired),
      'You slept badly (3/10) and are very sore (8/10).',
    );
    expect(
      plainSummary(tired, who: 'Riya'),
      'Riya slept badly (3/10) and is very sore (8/10).',
    );
    expect(
      plainSummary(tired, today: false),
      'From your last check-in: you slept badly (3/10) and are very sore (8/10).',
    );
    expect(
      plainSummary(fine),
      'Nothing to worry about: sleep 8/10, energy 7/10, soreness 2/10.',
    );
    expect(plainSummary(const {}), 'Nothing to worry about.');
  });

  test('advice follows the level and the worst answer', () {
    expect(plainAdvice(fine, 'green'), 'Train as planned.');
    expect(
      plainAdvice(tired, 'red'),
      'Rest today, or keep it very light. Warm up slowly and stop if anything hurts.',
    );
    expect(
      plainAdvice(tired, 'yellow', coach: true),
      'Train them, but easier than usual. Ask where it hurts before training.',
    );
    expect(
      plainAdvice(null, 'green', coach: true),
      'They can train as planned.',
    );
  });

  test('one score means one thing to everybody', () {
    expect([null, 44, 45, 59, 60].map(readyLevel), [
      'unknown',
      'red',
      'yellow',
      'yellow',
      'green',
    ]);
  });

  test('a high injury risk holds back a ready athlete', () {
    expect(adviceLevel('green', 'red'), 'yellow');
    expect(adviceLevel('yellow', 'red'), 'red');
    expect(adviceLevel('red', 'red'), 'red');
    expect(adviceLevel('green', 'yellow'), 'green');
  });
}
