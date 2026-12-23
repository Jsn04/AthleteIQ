import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import '../../../core/web/nav.dart';
import '../../../core/web/web_form.dart';
import '../../../core/web/web_kit.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../../squad/application/squad_providers.dart';
import 'widgets/gym_parts.dart';

/// Every session the trainers have logged: `/gym-training-log`.
class TrainingLogScreen extends ConsumerStatefulWidget {
  const TrainingLogScreen({super.key});

  @override
  ConsumerState<TrainingLogScreen> createState() => _TrainingLogScreenState();
}

class _TrainingLogScreenState extends ConsumerState<TrainingLogScreen> {
  String? _only;

  Future<void> _refresh() async {
    ref
      ..invalidate(rosterProvider)
      ..invalidate(gymSessionsProvider);
    await ref.read(gymSessionsProvider.future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(gymSessionsProvider);
    final members = ref.watch(rosterProvider).value ?? const [];
    final all = sessions.value ?? const [];
    final shown = [
      for (final l in all)
        if (_only == null || norm(l['athlete_name']) == norm(_only)) l,
    ];

    Widget tab(String label, String? name) => Pill(
      label,
      on: _only == name,
      size: 12,
      onTap: () => setState(() => _only = name),
    );

    return WebPage(
      lazy: true,
      onRefresh: _refresh,
      children: [
        Column(
          key: const ValueKey('header'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Opacity(
                  opacity: .8,
                  child: WebLogo(height: 28, onTap: () => goHome(context)),
                ),
                const SizedBox(width: 12),
                const Tag('Training Log', colour: Tw.purple400, weight: black),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'All sessions logged · ${all.length} total',
              style: tx(14, Tw.gray500),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                QuietButton('← Dashboard', onTap: () => goHome(context)),
                const SizedBox(width: 8),
                WebButton(
                  'Logout',
                  onTap: () => logout(ref),
                  colour: Tw.rose500,
                  size: 14,
                ),
              ],
            ),
          ],
        ),
        const Gap(32),
        if (members.isNotEmpty) ...[
          Wrap(
            key: const ValueKey('members'),
            spacing: 8,
            runSpacing: 8,
            children: [
              tab('All Members', null),
              for (final m in members)
                tab(Fmt.firstName('${m['name']}'), '${m['name']}'),
            ],
          ),
          const Gap(24),
        ],
        if (!sessions.hasValue)
          sessions.hasError
              ? LoadFailed(onRetry: _refresh)
              : const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: Spinner()),
                )
        else if (shown.isEmpty)
          WebCard(
            padding: const EdgeInsets.all(48),
            child: Column(
              children: [
                Text(
                  'No sessions logged yet',
                  style: tx(16, Tw.gray400, weight: bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Use the "+ Log Session" button on a member card to log your first session.',
                  textAlign: TextAlign.center,
                  style: tx(14, Tw.gray500),
                ),
                const SizedBox(height: 24),
                WebButton(
                  'Go to Dashboard →',
                  onTap: () => goHome(context),
                  fill: Tw.purple600,
                  size: 14,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 10,
                  ),
                ),
              ],
            ),
          )
        else
          for (final (i, l) in shown.indexed) ...[
            _Session(l, key: ValueKey('${l['id'] ?? i} ${l['created_at']}')),
            const Gap(16),
          ],
      ],
    );
  }
}

class _Session extends StatelessWidget {
  const _Session(this.log, {super.key});

  final Json log;

  @override
  Widget build(BuildContext context) {
    final notes = '${log['notes'] ?? ''}'.trim();
    Tag tag(String text, Color colour, {Color? fill, Color? border}) => Tag(
      text,
      colour: colour,
      fill: fill,
      border: border,
      size: 12,
      radius: 8,
      tracking: 0,
      upper: false,
    );
    Widget box(String label, Widget child) => WebCard.inset(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Label(label), const SizedBox(height: 6), child],
      ),
    );
    Widget small(Object value, Color colour) => Tag(
      '$value',
      colour: colour,
      size: 12,
      weight: black,
      radius: 8,
      tracking: 0,
      upper: false,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    );

    return WebCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${log['athlete_name'] ?? ''}',
                      style: tx(16, Colors.white, weight: black),
                    ),
                    Label(Fmt.fullDate(rowTime(log)), weight: bold),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    if (log['workout_type'] != null)
                      tag('${log['workout_type']}', Tw.purple300),
                    if (log['session_duration'] != null)
                      tag(
                        '${log['session_duration']} min',
                        Tw.gray300,
                        fill: Tw.gray700,
                        border: Tw.gray700,
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (parts(log).isNotEmpty) ...[
            const SizedBox(height: 16),
            const Label('Body Part Trained'),
            const SizedBox(height: 8),
            BodyParts(log),
          ],
          const SizedBox(height: 16),
          PairGrid(
            gap: 12,
            children: [
              if (log['intensity'] != null)
                box(
                  'Intensity',
                  small(log['intensity'], intensityColour(log['intensity'])),
                ),
              if (log['progression'] != null)
                box(
                  'Weight',
                  Text(
                    '${log['progression']}',
                    style: tx(14, switch (log['progression']) {
                      'Heavier' => Tw.purple400,
                      'Lighter' => Tw.blue400,
                      _ => Tw.gray400,
                    }, weight: black),
                  ),
                ),
              if (log['goal_progress'] != null)
                box(
                  'Goal Progress',
                  small(log['goal_progress'], goalColour(log['goal_progress'])),
                ),
            ],
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 16),
            WebCard.inset(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Label('Trainer Notes'),
                  const SizedBox(height: 4),
                  Text('"$notes"', style: tx(14, Tw.gray300, italic: true)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
