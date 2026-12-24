import 'package:athleteiq/features/squad/application/attention.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const fine = {'energy': 7, 'sleep': 6, 'soreness': 4, 'mood': 6};
  const sore = {'energy': 3, 'sleep': 5, 'soreness': 8, 'mood': 3};
  Map<String, dynamic> insight(int score, [String colour = 'green']) => {
    'risk': colour,
    'metrics': {'readiness': score},
  };
  Map<String, dynamic> risk(int score) => {
    'injury_risk_score': score,
    'risk_level': score >= 70
        ? 'red'
        : score >= 40
        ? 'yellow'
        : 'green',
  };

  test('a high injury risk says so, with the reason and rest', () {
    final a = attentionFor({'name': 'Dummy'}, insight(57), risk(78), sore)!;
    expect(a.level, 'red');
    expect(a.cause, 'Injury risk 78');
    expect(a.reason, contains('very sore (8/10)'));
    expect(a.advice, startsWith('Give them rest'));
  });

  test('low readiness is named, not the injury number', () {
    final a = attentionFor({'name': 'Swarali'}, insight(48), risk(25), fine)!;
    expect(a.level, 'yellow');
    expect(a.cause, 'Ready to train: 48/100');
    expect(a.reason, 'Not fully recovered yet.');
  });

  test('a colour the assistant wrote puts nobody on the list', () {
    expect(
      attentionFor({'name': 'Prayan'}, insight(64, 'red'), risk(11), fine),
      isNull,
    );
    expect(attentionFor({'name': 'New'}, null, null, null), isNull);
  });

  test('somebody flagged who has not checked in is still listed', () {
    final a = attentionFor({'name': 'Asha'}, insight(70), risk(72), null)!;
    expect(a.reason, startsWith('No check-in today'));
  });
}
