import 'package:flutter_test/flutter_test.dart';

import 'package:athleteiq/features/squad/data/squad_member.dart';

SquadMember withVerdict(String verdict) =>
    SquadMember(id: '1', name: 'Rida', sport: 'Skating', verdict: verdict);

SquadMember member({
  String name = 'Rida',
  int? readiness = 80,
  bool scored = true,
  bool checkedInToday = true,
  bool deceptionFlag = false,
  double? acwr,
  String riskLevel = 'low',
}) => SquadMember(
  id: '1',
  name: name,
  sport: 'Skating',
  readiness: readiness,
  scored: scored,
  checkedInToday: checkedInToday,
  deceptionFlag: deceptionFlag,
  acwr: acwr,
  riskLevel: riskLevel,
);

void main() {
  group('insightAvailable', () {
    test('is false when the backend sent its rate-limit sentence', () {
      // The bug that put "AI coach is resting" in the slot where an
      // athlete's verdict goes, beside their readiness score.
      final m = withVerdict('AI coach is resting — refresh in a moment.');
      expect(m.insightAvailable, isFalse);
    });

    test('is false when there is no verdict at all', () {
      expect(withVerdict('').insightAvailable, isFalse);
    });

    test('is true for a real insight', () {
      expect(withVerdict('Rida is holding up well.').insightAvailable, isTrue);
    });
  });

  group('headline', () {
    test('is short and complete, never an ellipsis', () {
      for (final m in [
        member(),
        member(readiness: 50),
        member(readiness: 20),
        member(checkedInToday: false),
        member(scored: false, readiness: null),
        member(deceptionFlag: true),
        member(acwr: 1.8),
        member(acwr: 0.5),
        member(riskLevel: 'high', readiness: 65),
      ]) {
        expect(m.headline, isNotEmpty);
        expect(m.headline, isNot(contains('…')));
        expect(
          m.headline.split(' ').length,
          lessThanOrEqualTo(6),
          reason: '"${m.headline}" is too long for a row',
        );
      }
    });

    test('says the strongest signal first', () {
      // No score at all beats everything: there is nothing to assess.
      expect(
        member(scored: false, readiness: null).headline.toLowerCase(),
        anyOf(
          contains('nothing'),
          contains('no check-ins'),
          contains('waiting'),
        ),
      );
      // Not having answered *today* is deliberately not a headline: before
      // the morning check-ins it is true of everyone and says nothing.
      expect(
        member(checkedInToday: false, readiness: 90).headline,
        'Good to go',
      );
      // A load spike outranks a comfortable score.
      expect(member(acwr: 1.9, readiness: 85).headline, contains('load'));
    });

    test('drops the accusatory wording for a mismatch', () {
      final line = member(deceptionFlag: true).headline.toLowerCase();
      expect(line, isNot(contains('deception')));
      expect(line, isNot(contains('risk')));
    });

    test('is stable for one athlete and varies across them', () {
      final rida = member(name: 'Rida');
      expect(rida.headline, member(name: 'Rida').headline);

      // Not a guarantee for any given pair, but twenty names on the same
      // signal should not all land on one phrasing.
      final names = [
        'Rida',
        'Kanika',
        'Swarali',
        'Prayan',
        'Neel',
        'Nimisha',
        'Deshana',
        'Kanan',
        'Arjun',
        'Meera',
      ];
      final lines = names.map((n) => member(name: n).headline).toSet();
      expect(lines.length, greaterThan(1));
    });
  });
}
