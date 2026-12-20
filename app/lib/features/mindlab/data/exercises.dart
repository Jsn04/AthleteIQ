/// Guided breathing and focus exercises for athletes, ported from the
/// Skating Association of Pune app's MindLab.
library;

/// How an exercise is drawn while it runs.
enum ExerciseKind { box, circle, sigh, bodyScan, visualise }

/// What a phase asks the athlete to do; picks its shade in the visuals.
enum PhaseMood { inhale, hold, exhale, guide }

/// When an exercise helps, for the filter chips on the MindLab page.
enum MindGoal {
  competitionDay('Competition day'),
  nerves('Nerves'),
  focus('Focus'),
  recover('Recover');

  const MindGoal(this.label);
  final String label;
}

/// How long a breathing session runs.
enum SessionLength {
  short('Short'),
  standard('Standard'),
  long('Long');

  const SessionLength(this.label);
  final String label;
}

/// An exercise's own background music, made by tool/mindlab_music.py.
class MindTrack {
  const MindTrack(this.title, this.sound);

  final String title;

  /// What you hear, e.g. "Guzheng & bamboo wind".
  final String sound;
}

const _tracks = <String, MindTrack>{
  'box': MindTrack('Bamboo Grove', 'Guzheng & bamboo wind'),
  '478': MindTrack('Moonlit Lake', 'Xiao flute & still water'),
  'sigh': MindTrack('Temple Bells', 'Singing bowls & wind chimes'),
  'bodyscan': MindTrack('Mountain Stream', 'Guqin & running water'),
  'visualise': MindTrack('Rising Sun', 'Dizi, yangqin & drum'),
};

class BreathPhase {
  const BreathPhase(this.label, this.seconds, this.mood);
  final String label;
  final int seconds;
  final PhaseMood mood;
}

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.tag,
    required this.description,
    required this.rounds,
    required this.kind,
    required this.phases,
    required this.goals,
    this.voice = false,
    this.lengths = const {},
  });

  final String id;
  final String name;
  final String tag;
  final String description;
  final int rounds;
  final ExerciseKind kind;
  final List<BreathPhase> phases;

  /// Spoken step by step (eyes closed), instead of read on screen.
  final bool voice;

  /// When it helps.
  final List<MindGoal> goals;

  /// Rounds for each length the athlete can pick (empty: one fixed length).
  final Map<SessionLength, int> lengths;

  /// The breathing pattern in seconds, e.g. "4 · 7 · 8" (empty for the
  /// guided ones).
  String get pattern =>
      voice ? '' : [for (final p in phases) '${p.seconds}'].join(' · ');

  /// The same exercise with [length]'s number of rounds.
  Exercise withLength(SessionLength length) {
    final r = lengths[length];
    if (r == null || r == rounds) return this;
    return Exercise(
      id: id,
      name: name,
      tag: tag,
      description: description,
      rounds: r,
      kind: kind,
      phases: phases,
      goals: goals,
      voice: voice,
      lengths: lengths,
    );
  }

  /// The music that plays under this exercise.
  MindTrack get track =>
      _tracks[id] ?? const MindTrack('Bamboo Grove', 'Guzheng & bamboo wind');

  /// Its file, relative to assets/.
  String get musicAsset =>
      'mindlab/music/${_tracks.containsKey(id) ? id : 'box'}.mp3';

  /// The recorded guidance for step [step] (voice exercises), relative to
  /// assets/. Made by tool/mindlab_voice.py.
  String voiceClip(int step) => 'mindlab/voice/${id}_${step + 1}.mp3';

  /// The whole session, in seconds.
  int get totalSeconds =>
      rounds * phases.fold<int>(0, (sum, p) => sum + p.seconds);

  String get lengthLabel {
    final s = totalSeconds;
    if (s < 60) return '${s}s';
    final m = (s / 60).round();
    return '$m min';
  }
}

const exercises = <Exercise>[
  Exercise(
    id: 'box',
    name: 'Box breathing',
    tag: 'Focus',
    description: 'Used by Navy SEALs to reduce stress and sharpen focus.',
    rounds: 6,
    kind: ExerciseKind.box,
    goals: [MindGoal.competitionDay, MindGoal.focus, MindGoal.nerves],
    lengths: {
      SessionLength.short: 3,
      SessionLength.standard: 6,
      SessionLength.long: 10,
    },
    phases: [
      BreathPhase('Inhale', 4, PhaseMood.inhale),
      BreathPhase('Hold', 4, PhaseMood.hold),
      BreathPhase('Exhale', 4, PhaseMood.exhale),
      BreathPhase('Hold', 4, PhaseMood.hold),
    ],
  ),
  Exercise(
    id: '478',
    name: '4-7-8 breathing',
    tag: 'Calm',
    description: "Dr. Andrew Weil's technique for anxiety relief and sleep.",
    rounds: 4,
    kind: ExerciseKind.circle,
    goals: [MindGoal.nerves, MindGoal.recover],
    lengths: {
      SessionLength.short: 2,
      SessionLength.standard: 4,
      SessionLength.long: 6,
    },
    phases: [
      BreathPhase('Inhale', 4, PhaseMood.inhale),
      BreathPhase('Hold', 7, PhaseMood.hold),
      BreathPhase('Exhale', 8, PhaseMood.exhale),
    ],
  ),
  Exercise(
    id: 'sigh',
    name: 'Physiological sigh',
    tag: 'Reset',
    description:
        'Stanford research: the fastest known way to reduce stress in real '
        'time.',
    rounds: 5,
    kind: ExerciseKind.sigh,
    goals: [MindGoal.nerves, MindGoal.competitionDay],
    lengths: {
      SessionLength.short: 3,
      SessionLength.standard: 5,
      SessionLength.long: 8,
    },
    phases: [
      BreathPhase('Inhale deeply', 3, PhaseMood.inhale),
      BreathPhase('Sniff to top up', 1, PhaseMood.hold),
      BreathPhase('Long exhale', 6, PhaseMood.exhale),
    ],
  ),
  Exercise(
    id: 'bodyscan',
    name: 'Body scan',
    tag: 'Release',
    description:
        'Sports psych technique to release tension before competition.',
    rounds: 1,
    kind: ExerciseKind.bodyScan,
    goals: [MindGoal.recover, MindGoal.competitionDay],
    voice: true,
    phases: [
      BreathPhase(
        "Let's begin. Find a comfortable position, sitting or lying down, "
        "and gently close your eyes. Breathe in slowly through your nose. "
        "And let it go. There's nothing you need to do right now. Just let "
        "your body settle.",
        21,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Bring your attention to your feet. The feet that carry you through '
        'training, day after day. Notice how they feel right now. Spread '
        'your toes a little. Then let them soften, completely.',
        18,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Move up to your calves and shins. These muscles work hard on every'
        ' push. If you find any tightness there, simply notice it. And as '
        'you breathe out, let it melt away.',
        17,
        PhaseMood.guide,
      ),
      BreathPhase(
        "Now your knees and thighs. Let them grow heavy. Feel them sinking "
        "down, warm and loose. There's no need to hold anything here.",
        15,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Bring your awareness to your hips, your lower back, and your '
        'stomach. This is where we often hold stress without knowing it. '
        'Breathe into this space. And let it soften.',
        17,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Notice your chest. Let your breathing find its own slow rhythm. '
        'Breathing in. And breathing out. Easy, and unhurried.',
        16,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Now let your shoulders drop, away from your ears. Feel the release'
        ' flow down your arms, through your elbows and wrists, all the way '
        'to your fingertips. Let your hands rest, open and still.',
        18,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Soften your neck. Unclench your jaw, and let your lips part '
        'slightly. Relax the small muscles around your eyes. Let your '
        'forehead be smooth.',
        15,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Now feel your whole body at once. From your toes, to the top of '
        'your head. Heavy, warm, and completely at ease.',
        13,
        PhaseMood.guide,
      ),
      BreathPhase(
        "Take one more deep breath in. And let it out slowly. Remember this"
        " feeling. It's always here for you. Before training, before a "
        "competition, whenever you need it. When you're ready, gently open your "
        "eyes.",
        21,
        PhaseMood.guide,
      ),
    ],
  ),
  Exercise(
    id: 'visualise',
    name: 'Pre-competition visualisation',
    tag: 'Perform',
    description:
        'Used by Olympic athletes: mentally rehearse your best performance.',
    rounds: 1,
    kind: ExerciseKind.visualise,
    goals: [MindGoal.competitionDay, MindGoal.focus],
    voice: true,
    phases: [
      BreathPhase(
        "Close your eyes, and take a slow, deep breath in. And breathe out."
        " Once more. In. And out. You've trained for this. Let's walk "
        "through your performance together.",
        19,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Picture yourself arriving at the venue. Hear the buzz of the '
        'crowd, the music, the sounds of the place. Notice how calm you '
        'feel inside. You belong here.',
        15,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Now see yourself warming up. Your body feels light and strong. Your'
        ' movements are smooth and sure. Everything flows, just like your'
        ' best day in training.',
        15,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Feel your kit fitted just right. Your shoes laced, your gear in'
        ' place. Everything is where it should be. You know exactly what to'
        ' do.',
        14,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Now step up to your start. Settle into your stance. Feel your '
        'weight balanced and ready. Your breathing is slow and '
        'steady. Your eyes are on what is ahead.',
        16,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Hear the signal. And go! Drive forward with quick, sharp '
        'energy. Find your rhythm. Strong, relaxed, and in control.',
        15,
        PhaseMood.guide,
      ),
      BreathPhase(
        "See yourself in the middle of your event. Staying composed through "
        "the hardest moment. Making each movement cleanly. Your body knows "
        "this. You've done it a thousand times.",
        16,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Then something gets hard. Your body starts to burn, or someone '
        'moves ahead of you. Notice how you stay calm. You breathe. You '
        'refocus. And you keep going, one moment at a time.',
        19,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Now the final stretch. Dig deep, and give everything you have '
        'left. Push all the way through to the end. Feel that pride. '
        'You gave your performance everything.',
        16,
        PhaseMood.guide,
      ),
      BreathPhase(
        'Take a deep breath in. And slowly let it out. Hold on to that '
        'feeling of strength and calm. You are ready. When you open your '
        'eyes, go out there, and do your best.',
        17,
        PhaseMood.guide,
      ),
    ],
  ),
];
