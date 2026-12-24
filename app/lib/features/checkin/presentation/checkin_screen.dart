import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../notifications/application/push_service.dart';
import '../../../core/constants/metrics.dart';
import '../../../core/network/api_client.dart';
import '../../../core/ui/nav.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/step_lanes.dart';
import '../../../core/widgets/motion.dart' show stillness;
import '../../athlete/application/athlete_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/data/session.dart';
import '../application/checkin_providers.dart';
import '../data/checkin.dart';
import '../data/checkin_repository.dart';
import 'done_screen.dart';
import 'widgets/chips.dart';
import 'widgets/rating_page.dart';

/// The daily check-in: four questions, a screen each, then a note.
class CheckInScreen extends ConsumerStatefulWidget {
  const CheckInScreen({super.key});

  @override
  ConsumerState<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends ConsumerState<CheckInScreen> {
  final _form = <String, int>{};
  final _sore = <String>{};
  final _reasons = <String>{};
  final _notes = TextEditingController();
  final _pages = PageController();
  int _at = 0;
  bool _sending = false;
  String? _error;

  /// Set once it has gone, with the check-in to compare it against.
  ({SubmitResult result, Map<String, dynamic>? last})? _done;

  @override
  void dispose() {
    _notes.dispose();
    _pages.dispose();
    super.dispose();
  }

  int get _left => Metric.all.length - _form.length;
  bool get _askWhere => (_form['soreness'] ?? 0) >= 5;

  void _rate(String key, int value) => setState(() {
    _form[key] = value;
    _error = null;
  });

  Future<void> _submit(Session me, CheckinHistory past) async {
    if (_left > 0 || _sending || !requireAccess(ref)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    // The choices travel inside the note, where the coach and the note
    // analysis already look.
    final note = [
      if (_askWhere && _sore.isNotEmpty) 'Sore: ${_sore.join(', ')}.',
      if (_reasons.isNotEmpty) '${_reasons.join(', ')}.',
      if (_notes.text.trim().isNotEmpty) _notes.text.trim(),
    ].join(' ');
    try {
      final result = await ref
          .read(checkinRepositoryProvider)
          .submit(
            Checkin(
              athleteName: me.athleteName,
              energy: _form['energy']!,
              sleep: _form['sleep']!,
              soreness: _form['soreness']!,
              mood: _form['mood']!,
              notes: note,
              takenAt: DateTime.now(),
            ),
            me.academyId,
          );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      ref.read(pushServiceProvider).answeredToday().ignore();
      ref
        ..invalidate(insightProvider(me.athleteName))
        ..invalidate(riskProvider(me.athleteName));
      setState(() {
        _sending = false;
        _done = (result: result, last: past.today ?? past.before.firstOrNull);
      });
      // After the comparison has been taken, so today is not compared with
      // itself.
      ref.invalidate(historyProvider(me.athleteName));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        if (!e.isPaymentRequired) {
          _error = "Your check-in didn't send. Your answers are still here, so check your connection and try again.";
        }
      });
    }
  }

  /// The page after the four ratings, for a note and a last look.
  static final _last = Metric.all.length;

  void _go(int to) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _at = to);
    stillness(context)
        ? _pages.jumpToPage(to)
        : _pages.animateToPage(
            to,
            duration: const Duration(milliseconds: 440),
            curve: const Cubic(.18, .9, .24, 1),
          );
  }

  void _back() {
    if (_sending) return;
    _at == 0 ? context.pop() : _go(_at - 1);
  }

  void _toggle(Set<String> set, String item) =>
      set.contains(item) ? set.remove(item) : set.add(item);

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final coach = me.staffWord;
    final tip = _left == 0 ? checkinAdvice(_form, [..._reasons], coach) : '';

    if (_done case final done?) {
      return CheckInDone(
        name: me.athleteName,
        form: _form,
        last: done.last,
        queued: done.result == SubmitResult.queued,
        tip: tip,
        coach: coach,
      );
    }

    // It only adds context, so a failure just leaves it out.
    final rows = ref.watch(historyProvider(me.athleteName)).value;
    final past = CheckinHistory.of(rows ?? const []);
    final rating = _at < _last;
    final given = !rating || _form.containsKey(Metric.all[_at].key);

    return PopScope(
      canPop: _at == 0 && !_sending,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        backgroundColor: Tw.gray900,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 24, 0),
                child: Row(
                  children: [
                    RoundIcon(
                      _at == 0 ? Icons.close_rounded : Icons.arrow_back_rounded,
                      label: _at == 0 ? 'Close' : 'Back',
                      onTap: _back,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: StepLanes(at: _at, of: _last + 1),
                    ),
                  ],
                ),
              ),
              if (_at == 0)
                if (past.today case final today?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: Tw.amber400,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'You checked in at ${DateFormat('h:mm a').format(rowTime(today)!).toLowerCase()}. Send another only if something has changed.',
                            style: tx(13.5, Tw.amber400, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final m in Metric.all)
                      RatingPage(
                        metric: m,
                        value: _form[m.key],
                        past: past,
                        onRate: (v) => _rate(m.key, v),
                        extra: m.key == 'soreness' && _askWhere
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Label('Where does it hurt?', size: 12),
                                  const SizedBox(height: 12),
                                  ToggleChips(
                                    options: bodyParts,
                                    picked: _sore,
                                    onToggle: (o) =>
                                        setState(() => _toggle(_sore, o)),
                                  ),
                                ],
                              )
                            : null,
                      ),
                    _review(me, past, coach, tip),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: FormError(_error!),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                child: AppButton(
                  _sending
                      ? 'Sending'
                      : rating
                      ? 'Next'
                      : 'Send check-in',
                  onTap: !given
                      ? null
                      : rating
                      ? () => _go(_at + 1)
                      : () => _submit(me, past),
                  busy: _sending,
                  fill: Tw.indigo600,
                  wide: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _review(
    Session me,
    CheckinHistory past,
    String coach,
    String tip,
  ) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Anything your $coach should know?',
            style: tx(29, Tw.ink, weight: bold, tracking: -.03, height: 1.2),
          ),
        ),
        const SizedBox(height: 22),
        ToggleChips(
          options: [
            for (final r in checkinReasons)
              if (!me.isGym || r != 'Competition soon') r,
          ],
          picked: _reasons,
          onToggle: (o) => setState(() => _toggle(_reasons, o)),
        ),
        const SizedBox(height: 16),
        AppInput(
          controller: _notes,
          hint: 'Add a note in your own words',
          lines: 3,
          maxLength: 500,
          capitals: TextCapitalization.sentences,
        ),
        const SizedBox(height: 22),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              for (final (i, m) in Metric.all.indexed)
                if (_form[m.key] case final v?) ...[
                  if (i > 0) Divider(height: 1, color: Tw.gray700),
                  _answer(i, m, v, past.compare(m, v)),
                ],
            ],
          ),
        ),
        if (tip.isNotEmpty) ...[
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.all(16),
            colour: Tw.indigo500.withValues(alpha: .1),
            border: Colors.transparent,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 20,
                  color: Tw.indigo400,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(tip, style: tx(14.5, Tw.gray200, height: 1.5)),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Your $coach${me.isGym ? '' : ' and parents'} can see your ratings and note.',
          textAlign: TextAlign.center,
          style: tx(13, Tw.gray500),
        ),
      ],
    ),
  );

  /// One rating, and a tap to go back and change it.
  Widget _answer(int page, Metric m, int value, Versus? versus) => Semantics(
    button: true,
    hint: 'Change it',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _sending ? null : () => _go(page),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            MetricIcon(m),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.label, style: tx(15, Tw.ink, weight: semibold)),
                  Text(
                    versus != null && versus.tone != Tone.same
                        ? versus.text
                        : m.wordFor(value),
                    style: tx(
                      13,
                      versus != null && versus.tone != Tone.same
                          ? versus.tone.colour
                          : Tw.gray500,
                    ),
                  ),
                ],
              ),
            ),
            Text('$value', style: score(28, Tw.ink)),
          ],
        ),
      ),
    ),
  );
}
