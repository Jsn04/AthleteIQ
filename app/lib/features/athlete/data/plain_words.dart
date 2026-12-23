import '../../../core/utils/json.dart';

/// What a check-in says and what to do about it, in everyday words. Used
/// when the assistant has not answered, so there is always something true
/// about this athlete to read instead of a slogan.
///
/// [who] is a first name when a coach is reading, and null when it is the
/// athlete.
String plainSummary(Json row, {String? who, bool today = true}) {
  final you = who == null;
  final weak = weakSpots(row, who: who);
  final when = today
      ? ''
      : you
      ? 'From your last check-in: '
      : 'From the last check-in: ';
  if (weak == null) {
    final numbers = [
      for (final (key, name) in const [
        ('sleep', 'sleep'),
        ('energy', 'energy'),
        ('soreness', 'soreness'),
      ])
        if (_of(row, key) case final v?) '$name $v/10',
    ];
    return '$when${today ? 'Nothing' : 'nothing'} to worry about'
        '${numbers.isEmpty ? '' : ': ${numbers.join(', ')}'}.';
  }
  return today || !you ? '$when$weak' : '${when}y${weak.substring(1)}';
}

/// The answers worth worrying about as one sentence, or null when all four
/// are fine.
String? weakSpots(Json row, {String? who}) {
  final you = who == null;
  final poor = [
    if (_of(row, 'sleep') case final v? when v <= 4) 'slept badly ($v/10)',
    if (_of(row, 'energy') case final v? when v <= 4)
      '${you ? 'have' : 'has'} little energy ($v/10)',
    if (_of(row, 'soreness') case final v? when v >= 7)
      '${you ? 'are' : 'is'} very sore ($v/10)',
    if (_of(row, 'mood') case final v? when v <= 4)
      '${you ? 'feel' : 'feels'} low ($v/10)',
  ];
  if (poor.isEmpty) return null;
  final all = poor.length == 1
      ? poor.single
      : '${poor.sublist(0, poor.length - 1).join(', ')} and ${poor.last}';
  return '${you ? 'You' : who} $all.';
}

/// One thing to do today. [level] is green, yellow or red.
String plainAdvice(Json? row, String level, {bool coach = false}) {
  num? v(String key) => row == null ? null : _of(row, key);
  final tip = switch (null) {
    _ when (v('soreness') ?? 0) >= 7 =>
      coach
          ? 'Ask where it hurts before training.'
          : 'Warm up slowly and stop if anything hurts.',
    _ when (v('sleep') ?? 10) <= 4 =>
      coach ? 'Ask how they have been sleeping.' : 'Go to bed earlier tonight.',
    _ when (v('energy') ?? 10) <= 4 =>
      coach
          ? 'Check they have eaten and had enough water.'
          : 'Eat well and drink enough water.',
    _ when (v('mood') ?? 10) <= 4 =>
      coach
          ? 'Have a quiet word with them.'
          : 'Talk to your coach if something is bothering you.',
    _ => null,
  };
  final plan = switch (level) {
    'red' =>
      coach
          ? 'Give them rest or very light training today.'
          : 'Rest today, or keep it very light.',
    'yellow' =>
      coach
          ? 'Train them, but easier than usual.'
          : 'Train, but go easier than usual.',
    _ when tip != null =>
      coach
          ? 'They can train. Ease off if they look tired.'
          : 'You can train. Ease off if you feel tired.',
    _ => coach ? 'They can train as planned.' : 'Train as planned.',
  };
  return [plan, ?tip].join(' ');
}

num? _of(Json row, String key) => row[key] is num ? row[key] as num : null;
