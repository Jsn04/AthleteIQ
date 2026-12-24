import 'package:athleteiq/features/performance/data/performance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('results read the way people say them', () {
    expect(shownResult(47.9, 'sec'), '47.9 sec');
    expect(shownResult(65.3, 'sec'), '1:05.3');
    expect(shownResult(120, 'sec'), '2:00');
    expect(shownResult(40, 'kg'), '40 kg');
    expect(shownResult(4.67, '/5'), '4.7 out of 5');
    expect(shownResult(3, '/5'), '3 out of 5');
  });

  test('times can be typed as a clock', () {
    expect(parsedResult('1:05.3', 'sec'), closeTo(65.3, .001));
    expect(parsedResult('47,9', 'sec'), 47.9);
    expect(parsedResult('1:05', 'kg'), isNull);
    for (final bad in ['', 'fast', '0', '-3', '1:75']) {
      expect(parsedResult(bad, 'sec'), isNull, reason: bad);
    }
  });

  test('an empty answer is empty', () {
    expect(Performance(const {}).isEmpty, isTrue);
    expect(
      Performance(const {
        'weeks': [
          {'sessions': 2},
        ],
      }).isEmpty,
      isFalse,
    );
  });
}
