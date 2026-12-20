/// MindLab's on-screen words. The Skating Association of Pune app reads these
/// from translation files; AthleteIQ is English only, so they live here.
abstract final class MindText {
  static const all = 'All';
  static const back = 'Back';
  static const begin = 'Begin';
  static const bodyArmsHands = 'Arms & hands';
  static const bodyCalves = 'Calves';
  static const bodyChest = 'Chest';
  static const bodyFeet = 'Feet';
  static const bodyHipsCore = 'Hips & core';
  static const bodyNeckJaw = 'Neck & jaw';
  static const bodyThighs = 'Thighs';
  static const breatheIn = 'breathe in';
  static const breatheNormally = 'Breathe normally';
  static const breatheOut = 'breathe out';
  static const calmTime = 'calm time';
  static const calmWithPractice = 'Noted. Calm gets easier with practice.';
  static const closeEyesListen = 'Close your eyes and listen';
  static const dayStreak = 'day streak';
  static const endSession = 'End session';
  static const fillingLungs = 'FILLING LUNGS';
  static const getComfortable = 'Get comfortable';
  static const getReadyCaps = 'GET READY';
  static const holdLower = 'hold';
  static const howDoYouFeel = 'How do you feel now?';
  static const lengthCaps = 'LENGTH';
  static const minThisWeek = 'min this week';
  static const mindDoneToday = 'Done for today. Nice work.';
  static const mindFewMinutes =
      'A few minutes a day builds a calm, focused mind.';
  static const mindHeadline = 'Calm your mind\nbefore you compete.';
  static String mindKeepStreak(int days) =>
      'One session today keeps your $days-day streak going.';
  static String mindRounds(String length, int rounds) =>
      '$length · $rounds rounds';
  static String mindSpokenSteps(int steps) =>
      '$steps spoken steps. Find a quiet spot, close your eyes and listen.';
  static String mindSteps(String length, int steps) => '$length · $steps steps';
  static const moodCalm = 'Calm';
  static const moodGreat = 'Great';
  static const moodOkay = 'Okay';
  static const moodTense = 'Tense';
  static const moodUneasy = 'Uneasy';
  static const musicOff = 'Turn music off';
  static const musicOn = 'Turn music on';
  static const pause = 'Pause';
  static const paused = 'Paused';
  static const relaxingCaps = 'RELAXING';
  static const releasingAir = 'RELEASING AIR';
  static const rememberCompetitionDay =
      'Remember this feeling on competition day.';
  static const resume = 'Resume';
  static String roundOf(int round, int total) => 'Round $round of $total';
  static const secondsCaps = 'SECONDS';
  static const sessionComplete = 'Session complete';
  static const settleIn = 'Settle in';
  static const spoken = 'Spoken';
  static String stepOfCaps(int step, int total) => 'STEP $step OF $total';
  static const tapPlayToCarryOn = 'Tap play to carry on';
  static String timeLeft(String time) => '$time left';
  static const toppingUp = 'TOPPING UP';
  static const tryAnother = 'Try another';
  static const voice = 'Voice';
  static const voiceOff = 'Turn voice off';
  static const voiceOn = 'Turn voice on';
  static const wholeBody = 'Whole body';
}
