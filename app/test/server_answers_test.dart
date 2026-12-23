import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/ui/tw.dart';
import 'package:athleteiq/core/utils/format.dart';
import 'package:athleteiq/features/auth/data/training_window.dart';
import 'package:athleteiq/features/messages/data/messages_repository.dart';

void main() {
  group('TrainingWindow.parse', () {
    test('reads the map the backend sends', () {
      final w = TrainingWindow.parse({'start': '17:00', 'end': '19:00'})!;
      expect(w.start, const TimeOfDay(hour: 17, minute: 0));
      expect(w.end, const TimeOfDay(hour: 19, minute: 0));
      expect(w.body, {'start': '17:00', 'end': '19:00'});
    });

    test('rescues the map text already saved on a phone', () {
      // Exactly what the old `?.toString()` wrote into SharedPreferences,
      // and what settings printed back at the coach.
      final w = TrainingWindow.parse('{end: 19:00, start: 17:00}')!;
      expect(w.start, const TimeOfDay(hour: 17, minute: 0));
      expect(w.end, const TimeOfDay(hour: 19, minute: 0));
    });

    test('reads the canonical stored form and round-trips', () {
      final w = TrainingWindow.parse('06:30-08:00')!;
      expect(w.stored, '06:30-08:00');
      expect(TrainingWindow.parse(w.stored)!.stored, '06:30-08:00');
    });

    test('a bare single time gets a two-hour window', () {
      final w = TrainingWindow.parse('18:00')!;
      expect(w.start, const TimeOfDay(hour: 18, minute: 0));
      expect(w.end, const TimeOfDay(hour: 20, minute: 0));
    });

    test('is null when there is nothing to read', () {
      expect(TrainingWindow.parse(null), isNull);
      expect(TrainingWindow.parse(''), isNull);
      expect(TrainingWindow.parse('whenever'), isNull);
    });
  });

  group('risk words', () {
    test('colours and words from the server mean the same', () {
      for (final (word, key) in [
        ('green', 'green'),
        ('LOW', 'green'),
        ('amber', 'yellow'),
        (' Moderate ', 'yellow'),
        ('red', 'red'),
        ('HIGH', 'red'),
      ]) {
        expect(Tw.riskKey(word), key, reason: word);
      }
    });

    test('an unknown word is not passed off as a verdict', () {
      for (final word in [null, '', 'banana']) {
        expect(
          Tw.riskKey(word),
          isNot(anyOf('red', 'yellow', 'green')),
          reason: '$word',
        );
      }
    });
  });

  group('cleanAiText', () {
    test('folds punctuation the bundled font cannot draw', () {
      // The model writes these correctly; DM Sans has no glyph for them,
      // so "20\u2011minute" rendered as a stray dot mid-word.
      expect(
        cleanAiText('Try a light 20\u2011minute walk'),
        'Try a light 20-minute walk',
      );
      expect(
        cleanAiText('push match\u2011intensity demands'),
        'push match-intensity demands',
      );
      expect(cleanAiText('\u201CEasy\u201D today'), '"Easy" today');
      expect(cleanAiText('Rest\u2026 then go'), 'Rest... then go');
      expect(cleanAiText('20\u00A0min'), '20 min');
    });

    test('strips markdown the prompt never asked for', () {
      expect(cleanAiText('**Rest** today'), 'Rest today');
      expect(cleanAiText('- Keep it easy'), 'Keep it easy');
      expect(cleanAiText('## Recovery'), 'Recovery');
    });

    test('collapses double spaces and unwraps quotes', () {
      expect(cleanAiText('Rest  well  today'), 'Rest well today');
      expect(cleanAiText('"Take it easy"'), 'Take it easy');
    });

    test('still swaps the jargon', () {
      expect(
        cleanAiText('High deception risk today').toLowerCase(),
        contains("effort and energy don't match"),
      );
    });

    test('leaves real full stops alone', () {
      // An earlier version rewrote any dot between two words as a hyphen,
      // on a misreading of what the model was sending.
      expect(cleanAiText('e.g. a walk'), 'e.g. a walk');
      expect(
        cleanAiText('Rest today.Keep it light'),
        'Rest today.Keep it light',
      );
    });

    test('gives a bare drill duration a unit', () {
      expect(drillDuration('15'), '15 min');
      expect(drillDuration('15-20 min'), '15-20 min');
      expect(drillDuration(''), '');
    });

    test('leaves a clean sentence alone', () {
      const line = 'Soreness is climbing, so drop the volume.';
      expect(cleanAiText(line), line);
    });
  });

  group('unread', () {
    Thread thread(String sender, int count) => Thread(
      athleteName: 'Kanan',
      lastText: 'Ok hello',
      lastSender: sender,
      lastAt: '',
      unreadCount: count,
    );

    test('a thread the coach spoke in last is read', () {
      // The bug: the inbox showed "You: Ok hello" with an unread 1.
      expect(thread('coach', 1).unread, 0);
    });

    test('an athlete reply is still unread', () {
      expect(thread('athlete', 1).unread, 1);
    });

    test('a read thread stays read', () {
      expect(thread('athlete', 0).unread, 0);
    });
  });
}
