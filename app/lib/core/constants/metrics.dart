import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The four things an athlete answers every morning, and the words that go
/// with each number. A bare 1–10 slider means different things to different
/// people; the anchor words are what make the data comparable.
class Metric {
  const Metric({
    required this.key,
    required this.label,
    required this.question,
    required this.icon,
    required this.colour,
    required this.words,
    this.reversed = false,
  });

  final String key;
  final String label;
  final String question;
  final IconData icon;
  final Color colour;

  /// Five anchors, from 1–2 up to 9–10.
  final List<String> words;

  /// True when a high number is a bad sign (soreness).
  final bool reversed;

  String wordFor(int v) => words[((v - 1) ~/ 2).clamp(0, 4)];

  static const all = [
    Metric(
      key: 'energy',
      label: 'Energy',
      question: 'How much is in the tank?',
      icon: Icons.bolt_rounded,
      colour: AppColors.energy,
      words: ['Empty', 'Low', 'Okay', 'Good', 'Flying'],
    ),
    Metric(
      key: 'sleep',
      label: 'Sleep',
      question: 'How well did you sleep?',
      icon: Icons.bedtime_rounded,
      colour: AppColors.sleep,
      words: ['Awful', 'Broken', 'Okay', 'Solid', 'Perfect'],
    ),
    Metric(
      key: 'soreness',
      label: 'Soreness',
      question: 'How sore are you today?',
      icon: Icons.healing_rounded,
      colour: AppColors.soreness,
      words: ['None', 'Slight', 'Noticeable', 'Sore', 'Very sore'],
      reversed: true,
    ),
    Metric(
      key: 'mood',
      label: 'Mood',
      question: 'How are you feeling in yourself?',
      icon: Icons.sentiment_satisfied_rounded,
      colour: AppColors.mood,
      words: ['Flat', 'Low', 'Fine', 'Good', 'Great'],
    ),
  ];
}

/// What a readiness score means in words. The app never shows a bare number
/// without the verdict next to it.
String verdictFor(num? score) {
  if (score == null) return 'No check-in yet';
  if (score >= 70) return 'Ready to train';
  if (score >= 45) return 'Manage the load';
  return 'Hold back today';
}

/// The same verdict in one word, for places too tight for a sentence.
String bandFor(num? score) {
  if (score == null) return 'NO DATA';
  if (score >= 70) return 'READY';
  if (score >= 45) return 'MANAGE';
  return 'HOLD';
}
