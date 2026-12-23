import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/format.dart';
import '../../../core/web/nav.dart';
import '../../../core/web/web_kit.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/data/session.dart';
import '../application/checkin_providers.dart';
import '../data/checkin.dart';
import '../data/checkin_repository.dart';
import 'done_screen.dart';
import 'widgets/chips.dart';
import 'widgets/rating_card.dart';

/// The daily check-in: `/checkin` on the website.
class CheckInScreen extends ConsumerStatefulWidget {
  const CheckInScreen({super.key});

  @override
  ConsumerState<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends ConsumerState<CheckInScreen> {
  /// Days the baseline needs before an athlete is compared with themselves.
  static const _baselineDays = 14;

  final _form = <String, int>{};
  final _sore = <String>{};
  final _reasons = <String>{};
  final _notes = TextEditingController();
  bool _sending = false;
  String? _error;

  /// Set once it has gone, with the check-in to compare it against.
  ({SubmitResult result, Map<String, dynamic>? last})? _done;

  @override
  void dispose() {
    _notes.dispose();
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

    // Both only add context, so a failure just leaves it out.
    final rows = ref.watch(historyProvider(me.athleteName)).value;
    final vitals = ref.watch(vitalsDoneProvider(me.athleteName)).value;
    final past = CheckinHistory.of(rows ?? const []);
    final first = Fmt.firstName(me.athleteName);

    return WebPage(
      children: [
        _header(me, first, coach, vitals ?? false),
        const Gap(24),
        if (past.today case final today?) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Tw.amber500.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Tw.amber500.withValues(alpha: .3)),
            ),
            child: Text(
              'You already checked in today at ${DateFormat('h:mm a').format(rowTime(today)!).toLowerCase()}. Send another only if something has changed.',
              style: tx(14, Tw.amber200),
            ),
          ),
          const Gap(16),
        ],
        for (final m in Metric.all) ...[
          RatingCard(
            metric: m,
            value: _form[m.key],
            past: past,
            onRate: (v) => _rate(m.key, v),
            extra: m.key == 'soreness' && _askWhere
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Where? Tap all that apply',
                        style: tx(12, Tw.gray300, weight: bold),
                      ),
                      const SizedBox(height: 8),
                      ToggleChips(
                        options: bodyParts,
                        picked: _sore,
                        onToggle: (o) => setState(() => _toggle(_sore, o)),
                      ),
                    ],
                  )
                : null,
          ),
          const Gap(16),
        ],
        WebCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Anything your $coach should know?',
                style: tx(16, Colors.white, weight: black),
              ),
              const SizedBox(height: 4),
              Text('Optional', style: tx(12, Tw.gray400)),
              const SizedBox(height: 12),
              ToggleChips(
                options: [
                  for (final r in checkinReasons)
                    if (!me.isGym || r != 'Competition soon') r,
                ],
                picked: _reasons,
                onToggle: (o) => setState(() => _toggle(_reasons, o)),
              ),
              const SizedBox(height: 12),
              WebInput(
                controller: _notes,
                hint: 'Add a note in your own words...',
                lines: 3,
                maxLength: 500,
                focus: Tw.blue500,
                capitals: TextCapitalization.sentences,
              ),
            ],
          ),
        ),
        const Gap(16),
        _today(me, past, coach, tip),
        if (rows != null) ...[const Gap(16), _progress(past)],
      ],
    );
  }

  void _toggle(Set<String> set, String item) =>
      set.contains(item) ? set.remove(item) : set.add(item);

  Widget _header(Session me, String first, String coach, bool vitals) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: DateFormat('EEEE d MMMM').format(DateTime.now()),
                    children: [
                      if (me.sport.isNotEmpty)
                        TextSpan(
                          text: ' · ${me.sport}',
                          style: const TextStyle(color: Tw.gray400),
                        ),
                    ],
                  ),
                  style: tx(12, Tw.blue400, weight: bold),
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    text: 'How are you ',
                    children: [
                      const TextSpan(
                        text: 'feeling',
                        style: TextStyle(color: Tw.blue400),
                      ),
                      TextSpan(text: ', $first?'),
                    ],
                  ),
                  style: tx(
                    30,
                    Colors.white,
                    weight: black,
                    tracking: tight,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          WebButton(
            'Logout',
            onTap: () => logout(ref),
            border: Tw.gray700,
            colour: Tw.gray400,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        'Four quick ratings. Honest answers help your $coach set the right session for you.',
        style: tx(14, Tw.gray400, height: relaxed),
      ),
      const SizedBox(height: 20),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _nav('Dashboard', () => goHome(context)),
          _nav(
            vitals ? 'Vitals Scan ✓ done today' : 'Vitals Scan',
            () => context.push(AppRoutes.vitals),
          ),
          _nav('Meditate', () => context.push(AppRoutes.meditation)),
        ],
      ),
    ],
  );

  Widget _nav(String label, VoidCallback onTap) => WebButton(
    label,
    onTap: onTap,
    border: Tw.gray700,
    colour: Tw.gray300,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
  );

  Widget _today(Session me, CheckinHistory past, String coach, String tip) {
    final standouts = [
      for (final m in Metric.all)
        if (_form[m.key] case final v?)
          if (past.compare(m, v) case final c? when c.tone != Tone.same) (m, c),
    ];
    return _Panel(
      title: 'Today so far',
      children: [
        Semantics(
          label: '${_form.length} of 4 rated',
          child: Row(
            children: [
              for (final (i, m) in Metric.all.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 6,
                    decoration: BoxDecoration(
                      color: _form.containsKey(m.key) ? m.track : Tw.gray700,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_left > 0)
          Text(
            '${_form.length} of 4 rated. Still to go: ${[for (final m in Metric.all)
              if (!_form.containsKey(m.key)) m.label.toLowerCase()].join(', ')}.',
            style: tx(14, Tw.gray300),
          )
        else
          DropIn(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (m, c) in standouts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.label,
                            style: tx(14, Tw.gray200, weight: bold),
                          ),
                        ),
                        Text(
                          c.text,
                          style: tx(14, c.tone.colour, weight: bold),
                        ),
                      ],
                    ),
                  ),
                if (standouts.isEmpty && past.before.length >= 3)
                  Text(
                    'All four are close to your usual.',
                    style: tx(14, Tw.gray300),
                  ),
                if (standouts.isNotEmpty || past.before.length >= 3)
                  const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Tw.blue500.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Tw.blue500.withValues(alpha: .2)),
                  ),
                  child: Text(tip, style: tx(14, Tw.gray100, height: relaxed)),
                ),
              ],
            ),
          ),
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Tw.red500.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Tw.red500.withValues(alpha: .3)),
              ),
              child: Text(_error!, style: tx(14, Tw.red300, weight: bold)),
            ),
          ),
        const SizedBox(height: 16),
        WebButton(
          _sending
              ? 'Sending...'
              : _left > 0
              ? 'Rate $_left more to send'
              : 'Send my check-in',
          onTap: _left > 0 ? null : () => _submit(me, past),
          busy: _sending,
          fill: Tw.blue600,
          offColour: Tw.gray300,
          size: 16,
          weight: black,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            'Your $coach${me.isGym ? '' : ' and parents'} can see your ratings and note.',
            textAlign: TextAlign.center,
            style: tx(12, Tw.gray400),
          ),
        ),
      ],
    );
  }

  Widget _progress(CheckinHistory past) {
    final days = past.total.clamp(0, _baselineDays);
    return _Panel(
      title: 'Your check-ins',
      children: [
        if (past.streak > 0)
          Text.rich(
            TextSpan(
              text: '${past.streak} ',
              style: tx(30, Tw.emerald400, weight: black),
              children: [
                TextSpan(
                  text:
                      ' ${past.streak == 1 ? 'day' : 'days'} in a row${past.today == null ? '. Check in today to keep it going.' : ''}',
                  style: tx(14, Tw.gray300),
                ),
              ],
            ),
          )
        else
          Text('Check in today to start a streak.', style: tx(14, Tw.gray300)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Personal baseline',
                style: tx(12, Tw.gray300, weight: bold),
              ),
            ),
            Text(
              '$days of $_baselineDays',
              style: tx(12, Tw.gray400, weight: bold),
            ),
          ],
        ),
        const SizedBox(height: 6),
        GrowBar(
          value: days / _baselineDays,
          colour: Tw.indigo500,
          track: Tw.gray700,
        ),
        const SizedBox(height: 8),
        Text(
          days >= _baselineDays
              ? 'Active. Your score now compares you with your own normal, not an average athlete.'
              : 'After $_baselineDays check-ins your score compares you with your own normal, not an average athlete.',
          style: tx(12, Tw.gray400, height: relaxed),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => WebCard(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: tx(14, Colors.white, weight: black)),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
}
