/// An athlete as the staff screens need them: identity, plus whatever the
/// readiness and risk endpoints had to say this morning.
class SquadMember {
  const SquadMember({
    required this.id,
    required this.name,
    required this.sport,
    this.parentPhone = '',
    this.parentEmail = '',
    this.readiness,
    this.riskLevel = 'unknown',
    this.riskScore,
    this.acwr,
    this.verdict = '',
    this.verdictStatus = 'ok',
    this.deceptionFlag = false,
    this.baselineActive = false,
    this.checkedInToday = false,
    this.scored = false,
  });

  final String id;
  final String name;
  final String sport;

  /// Where a parent update goes. Digits only, no country code: the broadcast
  /// screen adds +91, the same as the website does.
  final String parentPhone;
  final String parentEmail;

  /// 0–100, or null when there is no usable history yet. The difference
  /// matters: a missing score is not a low score, and no screen in this app
  /// is allowed to let a coach read it as one.
  final int? readiness;

  final String riskLevel;
  final int? riskScore;
  final double? acwr;
  final String verdict;

  /// The athlete's answers do not line up with their training load. Shown as
  /// a note to look into, never as an accusation.
  final bool deceptionFlag;

  final bool baselineActive;
  final bool checkedInToday;

  /// The readiness and risk calls have come back for this athlete. Until they
  /// have, a null readiness means "not read yet", not "nothing to read" — and
  /// the two must never look the same on screen.
  final bool scored;

  bool get hasData => readiness != null || riskScore != null;

  /// What the backend used to send in place of an insight when Groq had
  /// rate-limited it. /ai/injury-risk now returns `verdict_status` instead,
  /// but an app that has not been updated still talks to the same API and a
  /// phone can hold an old response, so the sentence stays recognised.
  static const rateLimitedSentence = 'AI coach is resting';

  /// 'ok' | 'rate_limited' | 'no_data' | 'error', from the endpoint.
  final String verdictStatus;

  bool get insightAvailable =>
      verdictStatus == 'ok' &&
      verdict.isNotEmpty &&
      !verdict.startsWith(rateLimitedSentence);

  /// A short, complete line for this athlete's row.
  ///
  /// Written here rather than trimmed from the AI paragraph. Cutting that
  /// paragraph gave every row "No significant risk signals…" with the end
  /// missing, which is the single thing that made the list look generated.
  /// This picks the strongest signal the row actually has and says it in
  /// six words or fewer, finished.
  ///
  /// Wording varies between athletes on the same signal, keyed off the
  /// name so a row says the same thing every time you look at it. The
  /// variants mean the same thing; only the phrasing moves.
  String get headline {
    List<String> variants;

    // Deliberately not "hasn't checked in today". Before the morning
    // check-ins land that is true of the whole squad, and twenty-one rows
    // saying it in three different ways is no more use than one. The hero
    // card carries today's count, and a green tick marks the rows that
    // have answered. What belongs here is what the number beside it means.
    //
    // "Hasn't checked in for 3 days" would belong here, but the row has no
    // last-check-in date to work it out from.
    if (!scored || readiness == null) {
      variants = const [
        'Nothing logged yet',
        'No check-ins to go on',
        'Waiting on a first check-in',
      ];
    } else if (deceptionFlag) {
      // Was "High deception risk", which reads as an accusation. It is a
      // mismatch between two numbers, so say that.
      variants = const [
        "Effort and energy don't match",
        'Answers pull in two directions',
        "Effort says one thing, energy another",
      ];
    } else if (acwr != null && acwr! >= 1.5) {
      variants = const [
        'Load spiked this week',
        'Big jump in training load',
        'Week is heavier than usual',
      ];
    } else if (acwr != null && acwr! > 0 && acwr! < 0.8) {
      variants = const [
        'Light week so far',
        'Training load is low',
        'Easier week than usual',
      ];
    } else if (riskLevel.toLowerCase() == 'high') {
      variants = const [
        'Worth a word before training',
        'Check in before the session',
        'See them before training',
      ];
    } else {
      final r = readiness!;
      if (r >= 75) {
        variants = const ['All clear', 'Good to go', 'Holding up well'];
      } else if (r >= 60) {
        variants = const [
          'Fine, keep an eye on it',
          'Steady, nothing flagged',
          'No problems showing',
        ];
      } else if (r >= 40) {
        variants = const [
          'Ease off a little',
          'Manage the load today',
          'Keep today lighter',
        ];
      } else {
        variants = const [
          'Hold them back today',
          'Rest before the next session',
          'Sit this one out',
        ];
      }
    }

    return variants[_nameSeed % variants.length];
  }

  /// A stable number from the name, so an athlete keeps their phrasing and
  /// two names next to each other usually land on different ones.
  int get _nameSeed =>
      name.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0x7fffffff);

  SquadMember copyWith({
    int? readiness,
    String? riskLevel,
    int? riskScore,
    double? acwr,
    String? verdict,
    String? verdictStatus,
    bool? deceptionFlag,
    bool? baselineActive,
    bool? checkedInToday,
    bool? scored,
  }) => SquadMember(
    id: id,
    name: name,
    sport: sport,
    readiness: readiness ?? this.readiness,
    riskLevel: riskLevel ?? this.riskLevel,
    riskScore: riskScore ?? this.riskScore,
    acwr: acwr ?? this.acwr,
    verdict: verdict ?? this.verdict,
    verdictStatus: verdictStatus ?? this.verdictStatus,
    deceptionFlag: deceptionFlag ?? this.deceptionFlag,
    baselineActive: baselineActive ?? this.baselineActive,
    checkedInToday: checkedInToday ?? this.checkedInToday,
    scored: scored ?? this.scored,
  );

  factory SquadMember.fromJson(Map<String, dynamic> j) => SquadMember(
    id: (j['id'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    sport: (j['sport'] ?? '').toString(),
    parentPhone: (j['parent_phone'] ?? '').toString(),
    parentEmail: (j['parent_email'] ?? '').toString(),
  );
}

/// Risk bands as the backend names them, worst first, so a list can be
/// sorted by "who do I look at before training starts".
const riskOrder = ['high', 'moderate', 'medium', 'low', 'unknown'];

int riskRank(String level) {
  final i = riskOrder.indexOf(level.toLowerCase());
  return i == -1 ? riskOrder.length : i;
}

/// The four buckets the dashboard filters by.
enum Band {
  all('Everyone'),
  ready('Ready'),
  manage('Manage'),
  hold('Hold back'),
  noData('No data');

  const Band(this.label);

  final String label;

  bool matches(SquadMember m) => switch (this) {
    Band.all => true,
    // Still loading is not the same as nothing to show, so an athlete who
    // has not been read yet does not land in the No data bucket.
    Band.noData => m.scored && m.readiness == null,
    Band.ready => m.readiness != null && m.readiness! >= 70,
    Band.manage =>
      m.readiness != null && m.readiness! >= 45 && m.readiness! < 70,
    Band.hold => m.readiness != null && m.readiness! < 45,
  };
}
