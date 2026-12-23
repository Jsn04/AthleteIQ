import 'package:athleteiq/features/athlete/data/term_meaning.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the load ratio in words', () {
    expect(loadMeaning(null), isNull);
    expect(loadMeaning(0), isNull);
    expect(loadMeaning(1.04), 'About the same training as usual this week.');
    expect(loadMeaning(1.18), 'About 20% more training than usual this week.');
    expect(loadMeaning(.6), 'About 40% less training than usual this week.');
    expect(loadMeaning(2.1), 'About 2.1 times the usual training this week.');
    expect(loadMeaning(2), 'About 2 times the usual training this week.');
  });

  test('the server\'s reasons keep their term and gain a meaning', () {
    expect(
      signalMeaning('Training spike — ACWR 2.1 above danger threshold of 1.5'),
      'About 2.1 times the usual training this week.',
    );
    expect(
      signalMeaning('Undertraining — ACWR 0.6 below 0.8'),
      'About 40% less training than usual this week.',
    );
    expect(
      signalMeaning(
        'Baseline alert: Soreness 2.1 std devs above personal normal',
      ),
      'Their soreness is much higher than it usually is.',
    );
    expect(
      signalMeaning('Baseline alert: Sleep 1.8 std devs below personal normal'),
      'Their sleep is much lower than it usually is.',
    );
    expect(signalMeaning('Coach notes mention pain or discomfort'), isNull);
  });

  test('effort in words', () {
    expect([null, 2, 4, 6, 8, 10].map(effortMeaning), [
      null,
      'very easy',
      'easy',
      'medium effort',
      'hard',
      'very hard',
    ]);
  });
}
