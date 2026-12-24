import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/sport_style.dart';
import '../../../../core/constants/sports.dart';
import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/live_motion.dart';
import '../../../../core/utils/json.dart';
import '../../data/athlete_profile.dart';
import 'photo_picker.dart';

/// What an athlete has typed so far, and the rules it has to pass. The
/// step-by-step form and the edit page are two layouts of this one thing.
class ProfileDraft extends ChangeNotifier {
  ProfileDraft({
    AthleteProfile from = const AthleteProfile(),
    this.gym = false,
    this.joining = false,
  }) : was = from,
       birth = from.dateOfBirth,
       gender = from.gender,
       sport = from.sport,
       level = from.level,
       goals = {
         if (gym)
           for (final g in from.sport.split(','))
             if (g.trim().isNotEmpty) g.trim(),
       } {
    String n(num? v) => v == null
        ? ''
        : v == v.roundToDouble()
        ? '${v.round()}'
        : '$v';
    name = _field(from.name);
    position = _field(from.position);
    height = _field(n(from.heightCm));
    weight = _field(n(from.weightKg));
    goal = _field(from.goal);
    phone = _field(from.phone);
    parentName = _field(from.parentName);
    parentPhone = _field(from.parentPhone);
    parentEmail = _field(from.parentEmail);
    emergencyName = _field(from.emergencyName);
    emergencyPhone = _field(from.emergencyPhone);
    medical = _field(from.medicalNotes);
    password = _field('');
    again = _field('');
  }

  final AthleteProfile was;
  final bool gym;

  /// A new profile is kept short: level is left for the edit page.
  final bool joining;
  final _all = <TextEditingController>[];

  late final TextEditingController name, position, height, weight, goal;
  late final TextEditingController phone, parentName, parentPhone, parentEmail;
  late final TextEditingController emergencyName, emergencyPhone, medical;
  late final TextEditingController password, again;

  DateTime? birth;
  String gender;
  String sport;
  String level;
  final Set<String> goals;
  Uint8List? photo;

  /// Problems are only pointed out once somebody has tried to go on.
  Map<String, String> errors = const {};

  TextEditingController _field(String text) {
    final c = TextEditingController(text: text)..addListener(_changed);
    _all.add(c);
    return c;
  }

  void change(VoidCallback how) {
    how();
    _changed();
  }

  /// A problem goes away as soon as it is put right. New ones wait until
  /// somebody tries to go on.
  void _changed() {
    if (errors.isNotEmpty) {
      final left = {for (final s in ProfileStep.values) ..._problems(s)};
      errors = {for (final key in errors.keys) key: ?left[key]};
    }
    notifyListeners();
  }

  int? get years => birth == null ? was.age : ageOn(birth!);
  bool get isMinor => (years ?? 99) < 18;

  /// Looks at one step and remembers what is wrong with it.
  bool check(ProfileStep step) {
    errors = _problems(step);
    notifyListeners();
    return errors.isEmpty;
  }

  Map<String, String> _problems(ProfileStep step) {
    final found = <String, String>{};
    String t(TextEditingController c) => c.text.trim();
    void phoneOk(String key, TextEditingController c, {bool must = false}) {
      if (t(c).isEmpty ? must : !isPhone(t(c))) {
        found[key] = 'Enter a 10-digit number.';
      }
    }

    void between(String key, TextEditingController c, num low, num high) {
      if (t(c).isEmpty) return;
      final v = num.tryParse(t(c));
      if (v == null || v < low || v > high) {
        found[key] = 'Between $low and $high.';
      }
    }

    switch (step) {
      case ProfileStep.about:
        // Some squads go by first names, so a changed one can be a single
        // word.
        if (joining && t(name).split(RegExp(r'\s+')).length < 2) {
          found['name'] = 'Enter your first and last name.';
        } else if (t(name).length < 2) {
          found['name'] = 'Enter your name.';
        }
        if (birth == null && was.age == null) {
          found['birth'] = 'Choose your date of birth.';
        }
      case ProfileStep.sport:
        if (gym && goals.isEmpty) found['sport'] = 'Pick at least one goal.';
        if (!gym && sport.isEmpty) found['sport'] = 'Pick your sport.';
        between('height', height, 80, 250);
        between('weight', weight, 15, 250);
      case ProfileStep.contacts:
        phoneOk('phone', phone, must: gym);
        if (isMinor && t(parentName).isEmpty) {
          found['parentName'] = "Enter a parent's name.";
        }
        phoneOk('parentPhone', parentPhone, must: isMinor);
        if (t(parentEmail).isNotEmpty && !isEmail(t(parentEmail))) {
          found['parentEmail'] = 'That email looks unfinished.';
        }
        phoneOk('emergencyPhone', emergencyPhone);
      case ProfileStep.password:
        if (password.text.trim().length < 8) {
          found['password'] = 'At least 8 characters.';
        } else if (password.text != again.text) {
          found['again'] = 'The two passwords are different.';
        }
    }
    return found;
  }

  /// What goes to the server. Age is kept filled in for the website, which
  /// still reads it.
  Json toJson({bool joining = false}) {
    String t(TextEditingController c) => c.text.trim();
    return {
      'name': t(name).replaceAll(RegExp(r'\s+'), ' '),
      'sport': gym ? goals.join(', ') : sport,
      'date_of_birth': birth == null
          ? null
          : DateFormat('yyyy-MM-dd').format(birth!),
      'age': years,
      'gender': gender,
      'position': t(position),
      'level': level,
      'height_cm': num.tryParse(t(height)),
      'weight_kg': num.tryParse(t(weight)),
      'goal': t(goal),
      'phone': t(phone),
      'parent_name': t(parentName),
      'parent_phone': t(parentPhone),
      'parent_email': t(parentEmail).toLowerCase(),
      'emergency_name': t(emergencyName),
      'emergency_phone': t(emergencyPhone),
      'medical_notes': t(medical),
      if (joining) 'password': password.text.trim(),
    };
  }

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }
}

enum ProfileStep {
  about('About you', 'So your coach knows who they are looking at.'),
  sport('Your sport', 'This shapes your sessions and your score.'),
  contacts('Contacts', 'Only your academy can see these.'),
  password('Your password', 'You will use it with your name to sign in.');

  const ProfileStep(this.title, this.text);

  final String title;
  final String text;
}

/// The fields of one step.
class ProfileFields extends StatelessWidget {
  const ProfileFields(this.draft, this.step, {super.key, this.joining = true});

  final ProfileDraft draft;
  final ProfileStep step;

  final bool joining;

  static const _gap = SizedBox(height: 18);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (step) {
        ProfileStep.about => _about(context),
        ProfileStep.sport => _sport(),
        ProfileStep.contacts => _contacts(),
        ProfileStep.password => _password(),
      },
    ),
  );

  List<Widget> _about(BuildContext context) => [
    if (joining) ...[
      Center(
        child: PhotoCircle(
          name: draft.name.text,
          photo: draft.photo,
          onPick: () async {
            final p = await pickPhoto(context);
            if (p != null) draft.change(() => draft.photo = p);
          },
        ),
      ),
      const SizedBox(height: 26),
    ],
    AppInput(
      controller: draft.name,
      label: 'Full name',
      hint: 'First and last name',
      capitals: TextCapitalization.words,
      autofill: const [AutofillHints.name],
      action: TextInputAction.done,
      error: draft.errors['name'],
    ),
    if (!joining)
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(
          'You sign in with this name. Your check-ins and messages move with it.',
          style: tx(13, Tw.gray500, height: 1.4),
        ),
      ),
    _gap,
    Named(
      'Date of birth',
      child: _Pick(
        text: draft.birth == null
            ? 'Choose a date'
            : DateFormat('d MMMM yyyy').format(draft.birth!),
        blank: draft.birth == null,
        icon: Icons.calendar_today_rounded,
        end: draft.birth == null ? null : '${ageOn(draft.birth!)} years',
        error: draft.errors['birth'],
        onTap: () async {
          final now = DateTime.now();
          final got = await showDatePicker(
            context: context,
            initialDate: draft.birth ?? DateTime(now.year - 15, now.month),
            firstDate: DateTime(now.year - 80),
            lastDate: DateTime(now.year - 4, now.month, now.day),
            initialDatePickerMode: DatePickerMode.year,
            helpText: 'Date of birth',
          );
          if (got != null) draft.change(() => draft.birth = got);
        },
      ),
    ),
    _gap,
    Named(
      'Gender',
      optional: true,
      child: GlidePills(
        options: genders,
        picked: genders.indexOf(draft.gender),
        onPick: (i) => draft.change(
          () => draft.gender = draft.gender == genders[i] ? '' : genders[i],
        ),
      ),
    ),
  ];

  List<Widget> _sport() => [
    if (draft.gym)
      Named(
        'Goals',
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in gymGoals)
              Choice(
                g,
                on: draft.goals.contains(g),
                onTap: () => draft.change(
                  () => draft.goals.contains(g)
                      ? draft.goals.remove(g)
                      : draft.goals.add(g),
                ),
              ),
          ],
        ),
      )
    else ...[
      Named(
        'Sport',
        child: GlidePills(
          options: kSports,
          icons: [for (final s in kSports) styleForSport(s).icon],
          picked: kSports.indexOf(draft.sport),
          onPick: (i) => draft.change(() => draft.sport = kSports[i]),
        ),
      ),
      _gap,
      AppInput(
        controller: draft.position,
        label: 'Position or event',
        hint: 'Goalkeeper, 500 m sprint, spin bowler',
        capitals: TextCapitalization.sentences,
      ),
      if (!draft.joining) ...[
        _gap,
        Named(
          'Level',
          optional: true,
          child: GlidePills(
            options: levels,
            picked: levels.indexOf(draft.level),
            onPick: (i) => draft.change(
              () => draft.level = draft.level == levels[i] ? '' : levels[i],
            ),
          ),
        ),
      ],
    ],
    if (draft.errors['sport'] case final text?) _Problem(text),
    _gap,
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: AppInput(
            controller: draft.height,
            label: 'Height',
            hint: 'cm',
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            maxLength: 5,
            error: draft.errors['height'],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AppInput(
            controller: draft.weight,
            label: 'Weight',
            hint: 'kg',
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            maxLength: 5,
            error: draft.errors['weight'],
          ),
        ),
      ],
    ),
    _gap,
    AppInput(
      controller: draft.goal,
      label: draft.gym ? 'What are you working towards?' : 'Season goal',
      hint: draft.gym
          ? 'Run 5 km without stopping'
          : 'Reach the state final in March',
      lines: 2,
      maxLength: 200,
      capitals: TextCapitalization.sentences,
    ),
  ];

  List<Widget> _contacts() => [
    AppInput(
      controller: draft.phone,
      label: 'Your phone',
      hint: '10 digits',
      icon: Icons.phone_outlined,
      keyboard: TextInputType.phone,
      maxLength: 16,
      error: draft.errors['phone'],
    ),
    if (!draft.gym || draft.isMinor) ...[
      const SizedBox(height: 28),
      SectionLabel(draft.isMinor ? 'Parent or guardian' : 'Parent (optional)'),
      const SizedBox(height: 14),
      AppInput(
        controller: draft.parentName,
        label: 'Name',
        hint: 'Full name',
        capitals: TextCapitalization.words,
        error: draft.errors['parentName'],
      ),
      _gap,
      AppInput(
        controller: draft.parentPhone,
        label: 'Phone',
        hint: '10 digits',
        icon: Icons.phone_outlined,
        keyboard: TextInputType.phone,
        maxLength: 16,
        error: draft.errors['parentPhone'],
      ),
      _gap,
      AppInput(
        controller: draft.parentEmail,
        label: 'Email, for the weekly report',
        hint: 'name@example.com',
        icon: Icons.mail_outline_rounded,
        keyboard: TextInputType.emailAddress,
        error: draft.errors['parentEmail'],
      ),
    ],
    const SizedBox(height: 28),
    const SectionLabel('In an emergency'),
    const SizedBox(height: 14),
    AppInput(
      controller: draft.emergencyName,
      label: 'Who to call',
      hint: 'Name',
      capitals: TextCapitalization.words,
    ),
    _gap,
    AppInput(
      controller: draft.emergencyPhone,
      label: 'Their phone',
      hint: '10 digits',
      icon: Icons.phone_outlined,
      keyboard: TextInputType.phone,
      maxLength: 16,
      error: draft.errors['emergencyPhone'],
    ),
    _gap,
    AppInput(
      controller: draft.medical,
      label:
          'Medical notes your ${draft.gym ? 'trainer' : 'coach'} should know',
      hint: 'Asthma, allergies, an old injury',
      lines: 3,
      maxLength: 500,
      capitals: TextCapitalization.sentences,
    ),
  ];

  List<Widget> _password() => [
    PasswordInput(
      controller: draft.password,
      label: 'Choose a password',
      hint: 'At least 8 characters',
      error: draft.errors['password'],
    ),
    _gap,
    PasswordInput(
      controller: draft.again,
      label: 'Type it again',
      hint: 'The same password',
      error: draft.errors['again'],
    ),
  ];
}

/// The round photo with a camera on its edge.
class PhotoCircle extends StatelessWidget {
  const PhotoCircle({
    super.key,
    required this.name,
    required this.photo,
    required this.onPick,
    this.size = 116,
    this.busy = false,
  });

  final String name;
  final Uint8List? photo;
  final VoidCallback onPick;
  final double size;
  final bool busy;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: photo == null ? 'Add a photo' : 'Change photo',
    excludeSemantics: true,
    onTap: busy ? null : onPick,
    child: GestureDetector(
      onTap: busy ? null : onPick,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            photo == null && name.trim().isEmpty
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: Tw.gray850,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.person_rounded,
                      size: size * .5,
                      color: Tw.gray600,
                    ),
                  )
                : Avatar(name, photo: photo, size: size),
            if (busy)
              const DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0x88000000),
                  shape: BoxShape.circle,
                ),
                child: Center(child: Spinner(size: 28, colour: Colors.white)),
              ),
            Align(
              alignment: Alignment.bottomRight,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Tw.indigo600,
                  shape: BoxShape.circle,
                  border: Border.all(color: Tw.gray900, width: 3),
                ),
                child: const Icon(
                  Icons.photo_camera_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Pick extends StatelessWidget {
  const _Pick({
    required this.text,
    required this.icon,
    required this.onTap,
    this.blank = false,
    this.end,
    this.error,
  });

  final String text;
  final IconData icon;
  final bool blank;
  final String? end;
  final String? error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Tw.gray850,
              borderRadius: BorderRadius.circular(16),
              border: error == null
                  ? null
                  : Border.all(color: Tw.red500.withValues(alpha: .6)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: Tw.gray500),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(text, style: tx(16, blank ? Tw.gray500 : Tw.ink)),
                ),
                if (end != null) Text(end!, style: tx(14, Tw.gray500)),
              ],
            ),
          ),
        ),
      ),
      if (error != null) _Problem(error!),
    ],
  );
}

class _Problem extends StatelessWidget {
  const _Problem(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 16, top: 8),
    child: Semantics(
      liveRegion: true,
      child: Text(text, style: tx(12, Tw.red400, weight: FontWeight.w500)),
    ),
  );
}
