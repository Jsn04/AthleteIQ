// One plain line to stand beside each technical number. The professional
// term stays where it is; this says what today's value of it means.

/// For a readiness level: green, yellow or red.
String? readyMeaning(String level) => switch (level) {
  'green' => 'Fit to train as planned',
  'yellow' => 'Not fully recovered yet',
  'red' => 'Body needs more rest',
  _ => null,
};

/// For an injury risk level: green, yellow or red.
String? riskMeaning(String? level) => switch (level) {
  'green' => 'Few warning signs right now.',
  'yellow' => 'Some warning signs. Keep an eye on them.',
  'red' => 'Several warning signs. Act on them today.',
  _ => null,
};

/// For the training load ratio (ACWR), where 1 is the usual amount.
String? loadMeaning(num? acwr) {
  if (acwr == null || acwr <= 0) return null;
  final more = ((acwr - 1) * 20).round() * 5;
  if (more.abs() < 10) return 'About the same training as usual this week.';
  if (more >= 90) {
    final times = acwr.toStringAsFixed(1).replaceFirst('.0', '');
    return 'About $times times the usual training this week.';
  }
  return 'About ${more.abs()}% ${more > 0 ? 'more' : 'less'} training than usual this week.';
}

/// For a session's RPE, the effort out of 10.
String? effortMeaning(num? rpe) => switch (rpe) {
  null || <= 0 => null,
  <= 2 => 'very easy',
  <= 4 => 'easy',
  <= 6 => 'medium effort',
  <= 8 => 'hard',
  _ => 'very hard',
};

/// For one of the reasons behind an injury risk, or null when the reason
/// already reads plainly.
String? signalMeaning(String signal) {
  final s = signal.toLowerCase();
  if (s.contains('acwr')) {
    final ratio = RegExp(r'acwr\s*([\d.]+)').firstMatch(s)?[1];
    return loadMeaning(num.tryParse(ratio ?? ''));
  }
  if (s.startsWith('baseline alert')) {
    final what = RegExp(r'alert:\s*(\w+)').firstMatch(s)?[1];
    if (what == null) return null;
    final higher = s.contains('above');
    return 'Their $what is much ${higher ? 'higher' : 'lower'} than it usually is.';
  }
  if (s.contains('hrv')) return 'Their heart shows the body is still tired.';
  if (s.contains('resting hr')) {
    return 'Their heart is beating faster than usual at rest.';
  }
  if (s.contains('deception') || s.contains('mismatch')) {
    return 'The coach saw a harder day than the athlete reported. Worth asking them.';
  }
  if (s.startsWith('suspicious')) {
    return 'They said they were not sore after a hard session. Worth asking them.';
  }
  if (s.contains('compensation')) {
    return 'They may be moving differently to protect a sore spot.';
  }
  if (s.contains('sleep deficit')) return 'They have slept badly all week.';
  return null;
}
