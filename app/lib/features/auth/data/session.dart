import 'package:shared_preferences/shared_preferences.dart';

import 'training_window.dart';

/// Who is signed in on this phone.
///
/// The website has one academy login shared by everybody in the building.
/// On a phone that is wrong, so the academy password is still the gate, and
/// after it each person says whether they are staff or an athlete. An athlete
/// session also carries their own name, which is what every screen filters by.
class Session {
  const Session({
    required this.academyId,
    required this.academyName,
    this.athleteName = '',
    this.sport = '',
    this.role = roleNone,
    this.academyType = 'sport',
    this.plan = 'free',
    this.trialEndsAt,
    this.sessionTime,
    this.coachName = '',
    this.coachSport = '',
    this.firstPassword = false,
    this.academyPass = '',
    this.pass = '',
  });

  static const roleNone = 'none';
  static const roleCoach = 'coach';
  static const roleAthlete = 'athlete';

  /// A parent looking at one child. [athleteName] is the child's name.
  static const roleParent = 'parent';

  final String academyId;
  final String academyName;
  final String athleteName;
  final String sport;
  final String role;

  /// 'sport' or 'gym'. A gym gets the same data with different words, and an
  /// attendance screen in place of squad session logging.
  final String academyType;

  final String plan;
  final String? trialEndsAt;

  /// The academy's usual training time, used for the check-in reminder.
  final String? sessionTime;

  /// What the coach is called. Blank until they fill it in on the academy
  /// screen, and the greeting falls back to "coach".
  final String coachName;

  /// Set when this coach looks after one sport only. Blank means all.
  final String coachSport;

  /// Whether this coach is still using the password every academy starts with.
  final bool firstPassword;

  /// What the server gave this phone when the academy signed in, and when
  /// this person did. See core/network/passes.dart.
  final String academyPass;
  final String pass;

  bool get isCoach => role == roleCoach;
  bool get isAthlete => role == roleAthlete;
  bool get isParent => role == roleParent;
  bool get needsRole => role == roleNone;
  bool get isGym => academyType == 'gym';

  /// What this academy calls its people and its staff.
  String get memberWord => isGym ? 'member' : 'athlete';
  String get membersWord => isGym ? 'members' : 'athletes';
  String get staffWord => isGym ? 'trainer' : 'coach';
  String get squadWord => isGym ? 'floor' : 'squad';

  /// Time left in the free trial, or null once the academy is paying.
  Duration? get trialTimeLeft {
    if (plan != 'free') return null;
    return DateTime.tryParse(trialEndsAt ?? '')?.difference(DateTime.now());
  }

  /// Days left in the free trial, or null once the academy is paying.
  int? get trialDaysLeft {
    if (plan != 'free') return null;
    final end = DateTime.tryParse(trialEndsAt ?? '');
    if (end == null) return null;
    return end.difference(DateTime.now()).inDays;
  }

  Session copyWith({
    String? athleteName,
    String? sport,
    String? role,
    String? plan,
    String? sessionTime,
    String? coachName,
    String? coachSport,
    bool? firstPassword,
    String? pass,
  }) => Session(
    academyId: academyId,
    academyName: academyName,
    athleteName: athleteName ?? this.athleteName,
    sport: sport ?? this.sport,
    role: role ?? this.role,
    academyType: academyType,
    plan: plan ?? this.plan,
    trialEndsAt: trialEndsAt,
    sessionTime: sessionTime ?? this.sessionTime,
    coachName: coachName ?? this.coachName,
    coachSport: coachSport ?? this.coachSport,
    firstPassword: firstPassword ?? this.firstPassword,
    academyPass: academyPass,
    pass: pass ?? this.pass,
  );

  static const _k = (
    id: 'academy_id',
    name: 'academy_name',
    athlete: 'athlete_name',
    sport: 'sport',
    role: 'role',
    type: 'academy_type',
    plan: 'plan',
    trial: 'trial_ends_at',
    time: 'session_time',
    coach: 'coach_name',
    coachSport: 'coach_sport',
    first: 'coach_first_password',
    gate: 'academy_pass',
    pass: 'pass',
  );

  static Future<Session?> load() async {
    final p = await SharedPreferences.getInstance();
    final id = p.getString(_k.id);
    final gate = p.getString(_k.gate) ?? '', pass = p.getString(_k.pass) ?? '';
    // Signed in before the server asked for a pass: once more, please.
    if (id == null || id.isEmpty || gate.isEmpty) return null;
    return Session(
      academyId: id,
      academyName: p.getString(_k.name) ?? '',
      athleteName: p.getString(_k.athlete) ?? '',
      sport: p.getString(_k.sport) ?? '',
      role: pass.isEmpty ? roleNone : p.getString(_k.role) ?? roleNone,
      academyType: p.getString(_k.type) ?? 'sport',
      plan: p.getString(_k.plan) ?? 'free',
      trialEndsAt: p.getString(_k.trial),
      // Through the parser, so a phone holding the old map text from
      // before this was typed gets a usable window rather than being
      // stuck showing it.
      sessionTime: TrainingWindow.parse(p.getString(_k.time))?.stored,
      coachName: p.getString(_k.coach) ?? '',
      coachSport: p.getString(_k.coachSport) ?? '',
      firstPassword: p.getBool(_k.first) ?? false,
      academyPass: gate,
      pass: pass,
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_k.id, academyId);
    await p.setString(_k.name, academyName);
    await p.setString(_k.athlete, athleteName);
    await p.setString(_k.sport, sport);
    await p.setString(_k.role, role);
    await p.setString(_k.type, academyType);
    await p.setString(_k.plan, plan);
    if (trialEndsAt != null) await p.setString(_k.trial, trialEndsAt!);
    if (sessionTime != null) await p.setString(_k.time, sessionTime!);
    await p.setString(_k.coach, coachName);
    await p.setString(_k.coachSport, coachSport);
    await p.setBool(_k.first, firstPassword);
    await p.setString(_k.gate, academyPass);
    await p.setString(_k.pass, pass);
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    for (final key in [
      _k.id,
      _k.name,
      _k.athlete,
      _k.sport,
      _k.role,
      _k.type,
      _k.plan,
      _k.trial,
      _k.time,
      _k.coach,
      _k.coachSport,
      _k.first,
      _k.gate,
      _k.pass,
    ]) {
      await p.remove(key);
    }
  }
}
