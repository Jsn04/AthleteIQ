import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/ui/tab_shell.dart';
import '../../../core/ui/tw.dart';
import '../../../core/utils/test_env.dart';
import '../../../core/widgets/motion.dart';
import '../application/mindlab_audio.dart';
import '../application/mindlab_progress.dart';
import '../data/exercises.dart';
import 'mind_text.dart';
import 'mindlab_visuals.dart';

const _stage = MindColors.stage;
const _raised = MindColors.raised;
const _accent = MindColors.indigo;
const _mist = MindColors.mist;
const _muted = MindColors.muted;
const _faint = MindColors.faint;

/// Loops that never end are kept still in tests and when the phone asks
/// for less motion.
bool _still(BuildContext context) =>
    inFlutterTest || MediaQuery.disableAnimationsOf(context);

/// MindLab: science-backed breathing and focus exercises for competition day.
/// Pick one, choose how long, and a guided session runs with soft music
/// and, for the eyes-closed ones, a calm voice. Sessions are counted on
/// the phone for the streak.
class MindLabScreen extends StatefulWidget {
  const MindLabScreen({super.key, this.progress});

  /// For tests; otherwise the screen keeps its own.
  final MindProgress? progress;

  @override
  State<MindLabScreen> createState() => _MindLabScreenState();
}

class _MindLabScreenState extends State<MindLabScreen>
    with WidgetsBindingObserver {
  static const _musicKey = 'mindlab.music';
  static const _voiceKey = 'mindlab.voice';

  final _audio = MindLabAudio();
  late final MindProgress _progress = widget.progress ?? MindProgress();
  bool _music = true;
  bool _voice = true;

  /// Music at full level, or lower under a spoken exercise so the voice
  /// stays clear.
  double get _volume => _running?.voice ?? false ? 0.4 : 1.0;

  MindGoal? _goal;
  Exercise? _running;
  Exercise? _finished;
  MindSession? _last;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _progress.load();
    _loadSwitches();
  }

  /// The music and voice switches are remembered on this phone.
  Future<void> _loadSwitches() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _music = prefs.getBool(_musicKey) ?? true;
      _voice = prefs.getBool(_voiceKey) ?? true;
    });
  }

  Future<void> _saveSwitch(String key, bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, on);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_running == null) return;
    if (state == AppLifecycleState.resumed) {
      if (_music) _audio.resumeMusic();
    } else {
      _audio.pauseAll();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_running != null) {
      // Not while the tree is being taken down, when nothing may rebuild.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => immersive.value = false,
      );
    }
    _audio.dispose();
    if (widget.progress == null) _progress.dispose();
    super.dispose();
  }

  Future<void> _choose(Exercise e) async {
    HapticFeedback.selectionClick();
    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SetupSheet(exercise: e),
    );
    if (picked != null && mounted) _start(picked);
  }

  void _start(Exercise e) {
    HapticFeedback.mediumImpact();
    // The session takes the whole screen: the tab bar steps aside.
    immersive.value = true;
    setState(() {
      _running = e;
      _finished = null;
      _last = null;
    });
    if (_music) _audio.startMusic(e.musicAsset, e.voice ? 0.4 : 1.0);
  }

  void _end({required bool completed}) {
    immersive.value = false;
    _audio
      ..stopSpeaking()
      ..stopMusic();
    final e = _running;
    setState(() {
      _finished = completed ? e : null;
      _running = null;
    });
    if (completed && e != null) {
      HapticFeedback.heavyImpact();
      _progress.add(e.id, e.totalSeconds).then((s) {
        if (mounted) setState(() => _last = s);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final running = _running;
    final finished = _finished;
    final Widget page;
    if (running != null) {
      page = _Session(
        key: ValueKey('${running.id}-${running.rounds}'),
        exercise: running,
        voice: _voice,
        onVoice: (v) {
          setState(() => _voice = v);
          _saveSwitch(_voiceKey, v);
          if (!v) _audio.stopSpeaking();
        },
        speak: (step) =>
            _audio.speak(running.voiceClip(step), running.phases[step].label),
        onPause: () {
          _audio.stopSpeaking();
          if (_music) _audio.setVolume(0.25);
        },
        onResume: () {
          if (_music) _audio.setVolume(_volume);
        },
        onDone: () => _end(completed: true),
        onStop: () => _end(completed: false),
      );
    } else if (finished != null) {
      page = _Done(
        exercise: finished,
        progress: _progress,
        session: _last,
        onAnother: () => setState(() => _finished = null),
        onBack: context.canPop() ? () => context.pop() : null,
      );
    } else {
      page = _Picker(
        progress: _progress,
        goal: _goal,
        onGoal: (g) => setState(() => _goal = g),
        music: _music,
        voice: _voice,
        onMusic: (v) {
          setState(() => _music = v);
          _saveSwitch(_musicKey, v);
        },
        onVoice: (v) {
          setState(() => _voice = v);
          _saveSwitch(_voiceKey, v);
        },
        onPick: _choose,
      );
    }
    return PopScope(
      // Back during a session ends it, rather than leaving the page.
      canPop: running == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && running != null) _end(completed: false);
      },
      // Every view has a dark top, so the status bar icons are light.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: ScaleTransition(
              scale: Tween(begin: 0.97, end: 1.0).animate(a),
              child: child,
            ),
          ),
          child: page,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Picker

class _Picker extends StatelessWidget {
  const _Picker({
    required this.progress,
    required this.goal,
    required this.onGoal,
    required this.music,
    required this.voice,
    required this.onMusic,
    required this.onVoice,
    required this.onPick,
  });
  final MindProgress progress;
  final MindGoal? goal;
  final ValueChanged<MindGoal?> onGoal;
  final bool music, voice;
  final ValueChanged<bool> onMusic, onVoice;
  final ValueChanged<Exercise> onPick;

  @override
  Widget build(BuildContext context) {
    final list = [
      for (final e in exercises)
        if (goal == null || e.goals.contains(goal)) e,
    ];
    return Scaffold(
      backgroundColor: Tw.gray900,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: ListenableBuilder(
              listenable: progress,
              builder: (context, _) => _Header(
                stats: progress.stats,
                music: music,
                voice: voice,
                onMusic: onMusic,
                onVoice: onVoice,
                onBack: context.canPop() ? () => context.pop() : null,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _GoalChips(goal: goal, onGoal: onGoal),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => FadeSlideIn(
                // A new filter replays the entrance.
                key: ValueKey('${goal?.name}-${list[i].id}'),
                index: i,
                child: _ExerciseCard(
                  exercise: list[i],
                  onTap: () => onPick(list[i]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The breathing logo, one calm line, the sound switches, and the streak.
class _Header extends StatelessWidget {
  const _Header({
    required this.stats,
    required this.music,
    required this.voice,
    required this.onMusic,
    required this.onVoice,
    this.onBack,
  });
  final MindStats stats;
  final bool music, voice;
  final ValueChanged<bool> onMusic, onVoice;

  /// Shown only when MindLab was opened on top of another page.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final nudge = stats.doneToday
        ? MindText.mindDoneToday
        : stats.streak > 0
        ? MindText.mindKeepStreak(stats.streak)
        : MindText.mindFewMinutes;
    return Container(
      decoration: const BoxDecoration(
        color: _stage,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(child: _HeaderGlow()),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, onBack == null ? 18 : 4, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (onBack != null) ...[
                        IconButton(
                          tooltip: MindText.back,
                          onPressed: onBack,
                          icon: const Icon(Icons.arrow_back_rounded),
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                      ],
                      const _BreathingLogo(),
                      const Spacer(),
                      _SoundButton(
                        on: music,
                        onIcon: Icons.music_note_rounded,
                        offIcon: Icons.music_off_rounded,
                        label: music ? MindText.musicOff : MindText.musicOn,
                        onTap: () => onMusic(!music),
                      ),
                      const SizedBox(width: 8),
                      _SoundButton(
                        on: voice,
                        onIcon: Icons.record_voice_over_rounded,
                        offIcon: Icons.voice_over_off_rounded,
                        label: voice ? MindText.voiceOff : MindText.voiceOn,
                        onTap: () => onVoice(!voice),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    MindText.mindHeadline,
                    style: tx(
                      26,
                      Colors.white,
                      weight: bold,
                      tracking: -.02,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _StatTile(
                          icon: Icons.local_fire_department_rounded,
                          value: stats.streak,
                          label: MindText.dayStreak,
                          lit: stats.doneToday,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatTile(
                          icon: Icons.timer_outlined,
                          value: stats.minutesThisWeek,
                          label: MindText.minThisWeek,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatTile(
                          icon: Icons.self_improvement_rounded,
                          value: stats.sessions,
                          label: stats.sessions == 1 ? 'session' : 'sessions',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    nudge,
                    style: const TextStyle(color: _muted, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Slow lights drifting behind the header.
class _HeaderGlow extends StatefulWidget {
  const _HeaderGlow();

  @override
  State<_HeaderGlow> createState() => _HeaderGlowState();
}

class _HeaderGlowState extends State<_HeaderGlow>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => AmbientBackdrop(
      t: _c.value * 60 * 2,
      color: _accent,
      breath: 0.5 + 0.5 * math.sin(_c.value * 2 * math.pi * 7.5),
    ),
  );
}

/// The MindLab logo with a glow that breathes in and out (4 s each way).
class _BreathingLogo extends StatefulWidget {
  const _BreathingLogo();

  @override
  State<_BreathingLogo> createState() => _BreathingLogoState();
}

class _BreathingLogoState extends State<_BreathingLogo>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
    value: 0.5,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 76,
    height: 76,
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final v = Curves.easeInOut.transform(_c.value);
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 56 + 20 * v,
              height: 56 + 20 * v,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _accent.withValues(alpha: 0.18 + 0.2 * v),
                    _accent.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
            Transform.scale(scale: 0.94 + 0.06 * v, child: child),
          ],
        );
      },
      child: Image.asset(
        'assets/mindlab/mindlab_logo.png',
        width: 62,
        height: 62,
        semanticLabel: 'MindLab',
      ),
    ),
  );
}

/// A number from the athlete's practice, counting up when it changes.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    this.lit = false,
  });
  final IconData icon;
  final int value;
  final String label;
  final bool lit;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: lit || value > 0 ? _accent : _muted),
            const SizedBox(width: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(end: value.toDouble()),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Text(
                '${v.round()}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _muted, fontSize: 11.5),
        ),
      ],
    ),
  );
}

class _SoundButton extends StatelessWidget {
  const _SoundButton({
    required this.on,
    required this.onIcon,
    required this.offIcon,
    required this.label,
    required this.onTap,
  });
  final bool on;
  final IconData onIcon, offIcon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Material(
      color: on ? _accent : Colors.white.withValues(alpha: 0.1),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          width: 40,
          height: 40,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(
              on ? onIcon : offIcon,
              key: ValueKey(on),
              size: 20,
              color: on ? Colors.white : _muted,
            ),
          ),
        ),
      ),
    ),
  );
}

/// "All · Race day · Nerves · Focus · Recover".
class _GoalChips extends StatelessWidget {
  const _GoalChips({required this.goal, required this.onGoal});
  final MindGoal? goal;
  final ValueChanged<MindGoal?> onGoal;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 64,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      children: [
        for (final g in <MindGoal?>[null, ...MindGoal.values])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _Chip(
              label: g == null ? MindText.all : g.label,
              on: g == goal,
              onTap: () {
                HapticFeedback.selectionClick();
                onGoal(g);
              },
            ),
          ),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? Tw.indigo600 : Tw.gray800,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: on ? Tw.indigo600 : Tw.gray400.withValues(alpha: 0.2),
          ),
        ),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 250),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: on ? Colors.white : Tw.gray200,
          ),
          child: Text(label),
        ),
      ),
    ),
  );
}

/// One exercise: a moving picture of it, its name, and how long it takes.
class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.exercise, required this.onTap});
  final Exercise exercise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    return PressScale(
      child: Material(
        color: Tw.gray800,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ExercisePreview(kind: e.kind, size: 76),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.name,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: Tw.gray200,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            e.tag.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: _accent,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              '  ·  ${e.lengthLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Tw.gray400,
                              ),
                            ),
                          ),
                          if (e.voice) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.headphones_rounded,
                              size: 14,
                              color: Tw.gray400,
                              semanticLabel: MindText.spoken,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        e.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: Tw.gray400,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: Tw.gray400),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Setup

/// Before a session: what it is, its pattern, how long, and Begin.
class _SetupSheet extends StatefulWidget {
  const _SetupSheet({required this.exercise});
  final Exercise exercise;

  @override
  State<_SetupSheet> createState() => _SetupSheetState();
}

class _SetupSheetState extends State<_SetupSheet> {
  SessionLength _length = SessionLength.standard;

  Exercise get _e => widget.exercise.withLength(_length);

  @override
  Widget build(BuildContext context) {
    final e = _e;
    final base = widget.exercise;
    return Container(
      decoration: const BoxDecoration(
        color: _stage,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        20 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _faint,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              ExercisePreview(kind: e.kind, size: 88),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.tag.toUpperCase(),
                      style: const TextStyle(
                        color: _accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      e.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        e.rounds > 1
                            ? MindText.mindRounds(e.lengthLabel, e.rounds)
                            : MindText.mindSteps(
                                e.lengthLabel,
                                e.phases.length,
                              ),
                        key: ValueKey(e.rounds),
                        style: const TextStyle(color: _muted, fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            e.description,
            style: const TextStyle(color: _mist, fontSize: 14.5, height: 1.45),
          ),
          const SizedBox(height: 18),
          if (!e.voice)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in e.phases)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _raised,
                      borderRadius: BorderRadius.circular(12),
                      border: Border(
                        left: BorderSide(
                          color: MindColors.forMood(p.mood),
                          width: 3,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${p.seconds}s',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          p.label,
                          style: const TextStyle(color: _muted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
              ],
            )
          else
            Row(
              children: [
                const Icon(Icons.headphones_rounded, color: _accent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    MindText.mindSpokenSteps(e.phases.length),
                    style: const TextStyle(color: _muted, fontSize: 13.5),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.music_note_rounded, color: _accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: e.track.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(text: '  ·  ${e.track.sound}'),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 13.5),
                ),
              ),
            ],
          ),
          if (base.lengths.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              MindText.lengthCaps,
              style: TextStyle(
                color: _muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: _raised,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  for (final l in SessionLength.values)
                    if (base.lengths.containsKey(l))
                      Expanded(
                        child: _LengthOption(
                          label: l.label,
                          time: base.withLength(l).lengthLabel,
                          on: l == _length,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _length = l);
                          },
                        ),
                      ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(e),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(MindText.begin),
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(54),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LengthOption extends StatelessWidget {
  const _LengthOption({
    required this.label,
    required this.time,
    required this.on,
    required this.onTap,
  });
  final String label, time;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    button: true,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: on ? _accent : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: on ? Colors.white : _mist,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              time,
              style: TextStyle(
                color: on ? Colors.white.withValues(alpha: 0.85) : _muted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// --------------------------------------------------------------- Session

/// A running exercise on the dark stage: a 3-2-1 lead-in, then the visual,
/// the step and the phase dots. Time is kept by a ticker so the visuals
/// move smoothly; pausing stops the clock (and leaving the app pauses).
class _Session extends StatefulWidget {
  const _Session({
    super.key,
    required this.exercise,
    required this.voice,
    required this.onVoice,
    required this.speak,
    required this.onPause,
    required this.onResume,
    required this.onDone,
    required this.onStop,
  });
  final Exercise exercise;
  final bool voice;
  final ValueChanged<bool> onVoice;

  /// Speaks step number [step] of the exercise.
  final Future<void> Function(int step) speak;
  final VoidCallback onPause, onResume, onDone, onStop;

  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _lead = Duration(seconds: 3);

  late final Ticker _ticker = createTicker(_tick);

  /// Session time before the last pause (the ticker restarts at zero).
  Duration _base = Duration.zero;
  Duration _now = Duration.zero;
  Duration _phaseStart = _lead;
  int _phase = 0;
  int _round = 1;
  int _leadLeft = 3;
  bool _started = false;
  bool _paused = false;
  bool _over = false;

  Exercise get _e => widget.exercise;
  BreathPhase get _p => _e.phases[_phase];
  bool get _leading => !_started;
  double get _t => _now.inMilliseconds / 1000;

  double get _progress =>
      ((_now - _phaseStart).inMilliseconds / (_p.seconds * 1000)).clamp(0, 1);

  int get _secondsLeft =>
      (_p.seconds - (_now - _phaseStart).inMilliseconds / 1000).ceil().clamp(
        1,
        _p.seconds,
      );

  /// 0-1 of the whole session, after the lead-in.
  double get _done =>
      ((_now - _lead).inMilliseconds / (_e.totalSeconds * 1000)).clamp(0, 1);

  /// How full of air the athlete is, for the background.
  double get _breath {
    if (_leading) return 0.3;
    return switch (_p.mood) {
      PhaseMood.inhale => _progress,
      PhaseMood.exhale => 1 - _progress,
      PhaseMood.hold =>
        _phase > 0 && _e.phases[_phase - 1].mood == PhaseMood.exhale ? 0 : 1,
      PhaseMood.guide => 0.5 + 0.5 * math.sin(_t * 0.8),
    };
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker.start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  void _enterPhase() {
    if (_e.voice && widget.voice) widget.speak(_phase);
    if (!_e.voice) HapticFeedback.lightImpact();
  }

  void _pause() {
    if (_paused || _over) return;
    _base = _now;
    _ticker.stop();
    widget.onPause();
    setState(() => _paused = true);
  }

  void _resume() {
    if (!_paused) return;
    HapticFeedback.selectionClick();
    setState(() => _paused = false);
    _ticker.start();
    widget.onResume();
    // The voice stopped mid-sentence: start the step again.
    if (_started && _e.voice && widget.voice) widget.speak(_phase);
  }

  void _tick(Duration elapsed) {
    if (_over) return;
    _now = _base + elapsed;
    if (!_started) {
      if (_now < _lead) {
        final left = ((_lead - _now).inMilliseconds / 1000).ceil();
        if (left != _leadLeft) {
          _leadLeft = left;
          HapticFeedback.selectionClick();
        }
        setState(() {});
        return;
      }
      _started = true;
      _enterPhase();
    }
    while (_now - _phaseStart >= Duration(seconds: _p.seconds)) {
      _phaseStart += Duration(seconds: _p.seconds);
      if (_phase + 1 < _e.phases.length) {
        _phase++;
      } else if (_round < _e.rounds) {
        _round++;
        _phase = 0;
      } else {
        _over = true;
        _ticker.stop();
        widget.onDone();
        return;
      }
      _enterPhase();
    }
    setState(() {});
  }

  String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final color = _leading ? _accent : MindColors.forMood(_p.mood);
    final still = _still(context);
    final left = (_e.totalSeconds * (1 - _done)).ceil();
    final hideLabel = _e.voice && widget.voice;

    final Widget label;
    final Object labelKey;
    if (_paused) {
      labelKey = 'paused';
      label = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            MindText.paused,
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 4),
          Text(
            MindText.tapPlayToCarryOn,
            style: TextStyle(color: _muted, fontSize: 14),
          ),
        ],
      );
    } else if (_leading) {
      labelKey = 'lead';
      label = Text(
        _e.voice ? MindText.getComfortable : MindText.breatheNormally,
        style: const TextStyle(
          color: _mist,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      );
    } else if (hideLabel) {
      labelKey = 'listen';
      label = const _Listening();
    } else {
      labelKey = '$_round-$_phase';
      label = Text(
        _p.label,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white,
          fontSize: _e.voice ? 15 : 28,
          height: 1.35,
          fontWeight: _e.voice ? FontWeight.w500 : FontWeight.w800,
          letterSpacing: _e.voice ? 0 : -0.5,
        ),
      );
    }

    return Scaffold(
      backgroundColor: _stage,
      body: Stack(
        children: [
          Positioned.fill(
            child: AmbientBackdrop(
              t: still ? 0 : _t,
              color: color,
              breath: _breath,
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  _topBar(color),
                  const SizedBox(height: 14),
                  // How far through the whole session.
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: SizedBox(
                            height: 4,
                            child: Stack(
                              children: [
                                const Positioned.fill(
                                  child: ColoredBox(color: _faint),
                                ),
                                FractionallySizedBox(
                                  widthFactor: _done,
                                  heightFactor: 1,
                                  child: const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          MindColors.indigoLight,
                                          _accent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        MindText.timeLeft(_clock(left)),
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    // Small phones get a smaller picture, never a cut one.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 300),
                        opacity: _paused ? 0.3 : 1,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 500),
                          transitionBuilder: (c, a) => FadeTransition(
                            opacity: a,
                            child: ScaleTransition(
                              scale: Tween(begin: 0.85, end: 1.0).animate(a),
                              child: c,
                            ),
                          ),
                          child: _leading
                              ? _LeadIn(
                                  key: const ValueKey('lead'),
                                  left: _leadLeft,
                                )
                              : _View(
                                  key: const ValueKey('view'),
                                  phase: _phase,
                                  progress: _progress,
                                  secondsLeft: _secondsLeft,
                                  color: color,
                                  exercise: _e,
                                  t: still ? 0 : _t,
                                ),
                        ),
                      ),
                    ),
                  ),
                  // The step, unless a voice is reading it (eyes closed).
                  SizedBox(
                    height: 96,
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        transitionBuilder: (c, a) => FadeTransition(
                          opacity: a,
                          child: ScaleTransition(
                            scale: Tween(begin: 0.92, end: 1.0).animate(a),
                            child: c,
                          ),
                        ),
                        child: KeyedSubtree(
                          key: ValueKey(labelKey),
                          child: label,
                        ),
                      ),
                    ),
                  ),
                  // Phase dots.
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    opacity: _leading ? 0 : 1,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _e.phases.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == _phase ? 24 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == _phase
                                  ? color
                                  : (i < _phase
                                        ? color.withValues(alpha: 0.35)
                                        : _faint),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: widget.onStop,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _mist,
                          side: const BorderSide(color: _faint),
                          minimumSize: const Size(150, 52),
                          shape: const StadiumBorder(),
                          backgroundColor: _stage.withValues(alpha: 0.4),
                        ),
                        child: Text(
                          MindText.endSession,
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 14),
                      _PauseButton(
                        paused: _paused,
                        onTap: _paused ? _resume : _pause,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// What's running, the round, the voice switch and the round dots.
  Widget _topBar(Color color) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _e.name.toUpperCase(),
              style: const TextStyle(
                color: _muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            if (_e.rounds > 1) ...[
              const SizedBox(height: 3),
              Text(
                MindText.roundOf(_round, _e.rounds),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      if (_e.voice)
        _StageChip(
          icon: widget.voice
              ? Icons.record_voice_over_rounded
              : Icons.voice_over_off_rounded,
          label: MindText.voice,
          on: widget.voice,
          onTap: () => widget.onVoice(!widget.voice),
        ),
      if (_e.rounds > 1) ...[
        const SizedBox(width: 10),
        for (var i = 0; i < _e.rounds; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.only(left: 5),
            width: _e.rounds > 8 ? 5 : 7,
            height: _e.rounds > 8 ? 5 : 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < _round
                  ? color.withValues(alpha: i < _round - 1 ? 0.4 : 1)
                  : _faint,
            ),
          ),
      ],
    ],
  );
}

class _PauseButton extends StatelessWidget {
  const _PauseButton({required this.paused, required this.onTap});
  final bool paused;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: paused ? MindText.resume : MindText.pause,
    child: Material(
      color: _accent,
      shape: const CircleBorder(),
      elevation: 0,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 60,
          height: 60,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (c, a) => RotationTransition(
              turns: Tween(begin: 0.75, end: 1.0).animate(a),
              child: ScaleTransition(scale: a, child: c),
            ),
            child: Icon(
              paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              key: ValueKey(paused),
              color: Colors.white,
              size: 30,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The 3-2-1 before the first breath.
class _LeadIn extends StatelessWidget {
  const _LeadIn({super.key, required this.left});
  final int left;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 220,
    height: 220,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: _accent.withValues(alpha: 0.35)),
            gradient: RadialGradient(
              colors: [
                _accent.withValues(alpha: 0.14),
                _accent.withValues(alpha: 0),
              ],
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(
                  scale: Tween(begin: 1.6, end: 1.0).animate(a),
                  child: c,
                ),
              ),
              child: Text(
                '$left',
                key: ValueKey(left),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 84,
                  height: 1,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              MindText.getReadyCaps,
              style: TextStyle(
                color: _accent,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _StageChip extends StatelessWidget {
  const _StageChip({
    required this.icon,
    required this.label,
    required this.on,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: on ? _accent.withValues(alpha: 0.16) : _raised,
    shape: StadiumBorder(side: BorderSide(color: on ? _accent : _faint)),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: on ? _accent : _muted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: on ? _accent : _muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "Close your eyes and listen" with a soft pulse, shown instead of the
/// words while the voice reads them.
class _Listening extends StatefulWidget {
  const _Listening();

  @override
  State<_Listening> createState() => _ListeningState();
}

class _ListeningState extends State<_Listening>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AnimatedBuilder(
        animation: _c,
        builder: (context, _) => SizedBox(
          width: 18,
          height: 18,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 6 + 12 * _c.value,
                height: 6 + 12 * _c.value,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _accent.withValues(alpha: 0.5 * (1 - _c.value)),
                ),
              ),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: _accent,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 10),
      Text(
        MindText.closeEyesListen,
        style: TextStyle(
          color: _muted,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

/// Picks the visual for the running exercise.
class _View extends StatelessWidget {
  const _View({
    super.key,
    required this.phase,
    required this.progress,
    required this.secondsLeft,
    required this.color,
    required this.exercise,
    required this.t,
  });
  final int phase;
  final double progress;
  final int secondsLeft;
  final Color color;
  final Exercise exercise;
  final double t;

  @override
  Widget build(BuildContext context) {
    final count = _Count(seconds: secondsLeft, color: color);
    switch (exercise.kind) {
      case ExerciseKind.box:
        return SizedBox(
          width: 300,
          height: 300,
          child: CustomPaint(
            painter: BoxBreathPainter(
              side: phase % 4,
              progress: progress,
              color: color,
            ),
            child: Center(child: count),
          ),
        );
      case ExerciseKind.circle:
        final mood = exercise.phases[phase].mood;
        final eased = Curves.easeInOut.transform(progress);
        final scale = switch (mood) {
          PhaseMood.inhale => 0.5 + 0.5 * eased,
          PhaseMood.exhale => 1 - 0.5 * eased,
          _ => 1.0,
        };
        return SizedBox(
          width: 300,
          height: 300,
          child: CustomPaint(
            painter: OrbPainter(scale: scale, mood: mood, t: t, color: color),
            child: Center(child: count),
          ),
        );
      case ExerciseKind.sigh:
        // Lungs fill to 80% on the breath in, top up on the sniff, then
        // empty on the long breath out.
        final fill = switch (phase) {
          0 => 0.8 * Curves.easeOut.transform(progress),
          1 => 0.8 + 0.2 * progress,
          _ => 1 - Curves.easeInOut.transform(progress),
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            count,
            const SizedBox(height: 18),
            SizedBox(
              width: 240,
              height: 204,
              child: CustomPaint(
                painter: LungsPainter(fill: fill, t: t, color: color),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              switch (phase) {
                0 => MindText.fillingLungs,
                1 => MindText.toppingUp,
                _ => MindText.releasingAir,
              },
              style: const TextStyle(
                color: _muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
            ),
          ],
        );
      case ExerciseKind.bodyScan:
        return _BodyScan(phase: phase, count: count, color: color, t: t);
      case ExerciseKind.visualise:
        final total = exercise.phases.length;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            count,
            const SizedBox(height: 16),
            SizedBox(
              width: 310,
              height: 200,
              child: CustomPaint(
                painter: TrackPainter(
                  done: (phase + progress) / total,
                  steps: total,
                  step: phase,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              MindText.stepOfCaps(phase + 1, total),
              style: const TextStyle(
                color: _muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
          ],
        );
    }
  }
}

/// The big seconds count.
class _Count extends StatelessWidget {
  const _Count({required this.seconds, required this.color});
  final int seconds;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '$seconds',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 56,
          height: 1,
          fontWeight: FontWeight.w800,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      const SizedBox(height: 4),
      Text(
        MindText.secondsCaps,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 2,
        ),
      ),
    ],
  );
}

/// Body scan: a figure with the part being relaxed lit up, and the list of
/// parts beside it.
class _BodyScan extends StatelessWidget {
  const _BodyScan({
    required this.phase,
    required this.count,
    required this.color,
    required this.t,
  });
  final int phase;
  final Widget count;
  final Color color;
  final double t;

  // Step 0 settles in, steps 1-7 move up the body, the last is all of it.
  static List<String> get parts => [
    MindText.bodyFeet,
    MindText.bodyCalves,
    MindText.bodyThighs,
    MindText.bodyHipsCore,
    MindText.bodyChest,
    MindText.bodyArmsHands,
    MindText.bodyNeckJaw,
  ];

  int? get _part => phase >= 1 && phase <= parts.length ? phase - 1 : null;

  String get _title => switch (phase) {
    0 => MindText.settleIn,
    _ when _part != null => parts[_part!],
    _ => MindText.wholeBody,
  };

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: 120,
        height: 270,
        child: CustomPaint(
          painter: BodyPainter(
            part: _part,
            whole: phase > parts.length,
            color: color,
            t: t,
          ),
        ),
      ),
      const SizedBox(width: 28),
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            MindText.relaxingCaps,
            style: TextStyle(
              color: _muted,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 3),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: Text(
              _title,
              key: ValueKey(_title),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 14),
          count,
          const SizedBox(height: 16),
          for (var i = 0; i < parts.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.5),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    width: i == _part ? 16 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color:
                          (_part != null && i <= _part!) || phase > parts.length
                          ? color.withValues(alpha: i == _part ? 1 : 0.4)
                          : _faint,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    parts[i],
                    style: TextStyle(
                      color: i == _part ? color : _muted,
                      fontSize: 11.5,
                      fontWeight: i == _part
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ],
  );
}

// ------------------------------------------------------------------ Done

List<(IconData, String)> get _moods => [
  (Icons.sentiment_very_dissatisfied_rounded, MindText.moodTense),
  (Icons.sentiment_dissatisfied_rounded, MindText.moodUneasy),
  (Icons.sentiment_neutral_rounded, MindText.moodOkay),
  (Icons.sentiment_satisfied_rounded, MindText.moodCalm),
  (Icons.sentiment_very_satisfied_rounded, MindText.moodGreat),
];

/// After a session: a check that draws itself, what was done, the streak,
/// and "How do you feel now?".
class _Done extends StatefulWidget {
  const _Done({
    required this.exercise,
    required this.progress,
    required this.session,
    required this.onAnother,
    required this.onBack,
  });
  final Exercise exercise;
  final MindProgress progress;

  /// The saved session, once it's saved (to note the mood on).
  final MindSession? session;
  final VoidCallback onAnother;
  final VoidCallback? onBack;

  @override
  State<_Done> createState() => _DoneState();
}

class _DoneState extends State<_Done> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..forward();
  int? _mood;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _feel(int m) {
    final s = widget.session;
    if (s == null) return;
    HapticFeedback.selectionClick();
    setState(() => _mood = m);
    widget.progress.setMood(s, m);
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.exercise;
    return Scaffold(
      backgroundColor: _stage,
      body: Stack(
        children: [
          const Positioned.fill(
            child: AmbientBackdrop(t: 0, color: _accent, breath: 0.2),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 150,
                      height: 150,
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (context, _) =>
                            CustomPaint(painter: _CheckPainter(_c.value)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FadeSlideIn(
                      child: Text(
                        MindText.sessionComplete,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FadeSlideIn(
                      index: 1,
                      child: Text(
                        e.name,
                        style: const TextStyle(color: _mist, fontSize: 16),
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeSlideIn(
                      index: 2,
                      child: ListenableBuilder(
                        listenable: widget.progress,
                        builder: (context, _) {
                          final stats = widget.progress.stats;
                          return Row(
                            children: [
                              _DoneStat(
                                value: e.lengthLabel,
                                label: MindText.calmTime,
                              ),
                              const SizedBox(width: 8),
                              _DoneStat(
                                value: e.rounds > 1
                                    ? '${e.rounds}'
                                    : '${e.phases.length}',
                                label: e.rounds > 1 ? 'rounds' : 'steps',
                              ),
                              const SizedBox(width: 8),
                              _DoneStat(
                                value: '${stats.streak}',
                                label: MindText.dayStreak,
                                icon: Icons.local_fire_department_rounded,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 28),
                    FadeSlideIn(
                      index: 3,
                      child: Column(
                        children: [
                          Text(
                            MindText.howDoYouFeel,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              for (var i = 0; i < _moods.length; i++)
                                _MoodButton(
                                  icon: _moods[i].$1,
                                  label: _moods[i].$2,
                                  on: _mood == i + 1,
                                  onTap: () => _feel(i + 1),
                                ),
                            ],
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 250),
                            child: _mood == null
                                ? const SizedBox(width: double.infinity)
                                : Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: Text(
                                      _mood! >= 4
                                          ? MindText.rememberCompetitionDay
                                          : MindText.calmWithPractice,
                                      style: const TextStyle(
                                        color: _muted,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    FilledButton(
                      onPressed: widget.onAnother,
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(220, 52),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        MindText.tryAnother,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (widget.onBack != null) ...[
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: widget.onBack,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _mist,
                          side: const BorderSide(color: _faint),
                          minimumSize: const Size(220, 52),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          MindText.back,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DoneStat extends StatelessWidget {
  const _DoneStat({required this.value, required this.label, this.icon});
  final String value, label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: _raised.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: _accent),
                const SizedBox(width: 4),
              ],
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: _muted, fontSize: 11.5)),
        ],
      ),
    ),
  );
}

class _MoodButton extends StatelessWidget {
  const _MoodButton({
    required this.icon,
    required this.label,
    required this.on,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: on,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 58,
        child: Column(
          children: [
            AnimatedScale(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutBack,
              scale: on ? 1.15 : 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? _accent : _raised,
                  border: Border.all(color: on ? _accent : _faint),
                ),
                child: Icon(icon, color: on ? Colors.white : _mist, size: 26),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: on ? _accent : _muted,
                fontSize: 11.5,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A ring that draws itself, then a tick, then a soft burst outwards.
class _CheckPainter extends CustomPainter {
  _CheckPainter(this.v);
  final double v;

  static double _part(double v, double from, double to) =>
      ((v - from) / (to - from)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.3;
    final ring = Curves.easeOutCubic.transform(_part(v, 0, 0.45));
    final tick = Curves.easeOutCubic.transform(_part(v, 0.35, 0.7));
    final burst = Curves.easeOut.transform(_part(v, 0.55, 1));

    // Burst: a ring and sparks moving out and fading.
    if (burst > 0 && burst < 1) {
      canvas.drawCircle(
        c,
        r * (1 + 0.6 * burst),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _accent.withValues(alpha: 0.5 * (1 - burst)),
      );
      for (var i = 0; i < 10; i++) {
        final a = i / 10 * 2 * math.pi - math.pi / 2;
        final dir = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(
          c + dir * r * (1.15 + 0.35 * burst),
          c + dir * r * (1.3 + 0.5 * burst),
          Paint()
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round
            ..color = (i.isEven ? _accent : MindColors.indigoLight).withValues(
              alpha: 1 - burst,
            ),
        );
      }
    }
    canvas
      ..drawCircle(
        c,
        r,
        Paint()..color = _accent.withValues(alpha: 0.14 * ring),
      )
      ..drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        2 * math.pi * ring,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = _accent,
      );
    if (tick > 0) {
      final path = Path()
        ..moveTo(c.dx - r * 0.42, c.dy + r * 0.02)
        ..lineTo(c.dx - r * 0.1, c.dy + r * 0.32)
        ..lineTo(c.dx + r * 0.45, c.dy - r * 0.3);
      final m = path.computeMetrics().first;
      canvas.drawPath(
        m.extractPath(0, m.length * tick),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = _accent,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.v != v;
}
