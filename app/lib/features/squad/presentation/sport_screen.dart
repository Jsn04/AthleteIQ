import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/web/nav.dart';
import '../../../core/web/polling.dart';
import '../../../core/web/web_kit.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../application/squad_providers.dart';

/// Everybody in one sport: `/sport/:name` on the website.
class SportScreen extends ConsumerStatefulWidget {
  const SportScreen({super.key, required this.sport});

  final String sport;

  @override
  ConsumerState<SportScreen> createState() => _SportScreenState();
}

class _SportScreenState extends ConsumerState<SportScreen> with Polling {
  @override
  void poll() => ref.invalidate(rosterProvider);

  Future<void> _refresh() async {
    poll();
    refreshVerdicts(ref);
    await ref.read(rosterProvider.future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final roster = ref.watch(rosterProvider);
    if (!roster.hasValue) {
      return WebPage(
        onRefresh: _refresh,
        children: [
          roster.hasError
              ? LoadFailed(onRetry: _refresh)
              : const PageSkeleton(),
        ],
      );
    }
    final people = [
      for (final a in roster.value!)
        if (norm(a['sport']) == norm(widget.sport)) a,
    ];
    return WebPage(
      lazy: true,
      onRefresh: _refresh,
      children: [
        Row(
          key: const ValueKey('header'),
          children: [
            WebLogo(onTap: () => goHome(context)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RisingTitle(
                    '${widget.sport} Dashboard'.toUpperCase(),
                    style: tx(30, Colors.white, weight: black, tracking: tight),
                  ),
                  const SizedBox(height: 4),
                  const Label('Live Wellness Updates', size: 12, weight: bold),
                ],
              ),
            ),
          ],
        ),
        _Counts(people, key: const ValueKey('counts')),
        const Gap(32),
        for (final a in people) ...[
          _Person(a, key: ValueKey(a['id'])),
          const Gap(16),
        ],
      ],
    );
  }
}

class _Counts extends ConsumerWidget {
  const _Counts(this.people, {super.key});

  final List<Json> people;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final levels = [
      for (final a in people)
        Tw.riskKey(
          ref.watch(insightProvider('${a['name']}')).value?['risk'] as String?,
        ),
    ];
    final red = levels.where((l) => l == 'red').length;
    final yellow = levels.where((l) => l == 'yellow').length;

    Widget pill(String text, Color fill, Color ink) => Tag(
      text,
      colour: ink,
      fill: fill,
      border: fill,
      size: 12,
      weight: black,
      tracking: 0,
      upper: false,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (red > 0 || yellow > 0)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Wrap(
              spacing: 8,
              children: [
                if (red > 0) pill('$red Critical', Tw.red500, Colors.white),
                if (yellow > 0)
                  pill('$yellow Caution', Tw.yellow500, Colors.black),
              ],
            ),
          ),
        const SizedBox(height: 32),
        PairGrid(
          children: [
            StatCard(
              label: 'Athletes',
              value: people.length,
              colour: Colors.white,
            ),
            StatCard(label: 'At Risk', value: red, colour: Tw.red400),
            StatCard(label: 'Caution', value: yellow, colour: Tw.yellow400),
            const StatCard(label: 'Status', value: 'Live', colour: Tw.green400),
          ],
        ),
      ],
    );
  }
}

class _Person extends ConsumerWidget {
  const _Person(this.athlete, {super.key});

  final Json athlete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = '${athlete['name'] ?? ''}';
    final insight = ref.watch(insightProvider(name)).value;
    final level = insight?['risk'] as String?;
    return WebCard(
      padding: const EdgeInsets.all(20),
      onTap: () => context.push(AppRoutes.athlete(name)),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: tx(18, Colors.white, weight: black)),
                    if (athlete['age'] != null)
                      Text(
                        '${athlete['age']} YEARS OLD',
                        style: tx(12, Tw.gray500, weight: bold),
                      ),
                  ],
                ),
              ),
              RiskBadge(level),
            ],
          ),
          const SizedBox(height: 16),
          if (insight?['score'] != null)
            WebCard.inset(
              colour: Tw.gray900,
              border: Tw.gray700,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'READINESS',
                      style: tx(12, Tw.gray500, weight: bold),
                    ),
                  ),
                  Figure(
                    insight!['score'],
                    style: tx(
                      24,
                      Tw.riskKey(level) == 'red' ? Tw.red400 : Tw.green400,
                      weight: black,
                    ),
                  ),
                ],
              ),
            )
          else
            WebCard.inset(
              dashed: true,
              colour: Tw.gray900,
              border: Tw.gray700,
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'WAITING FOR CHECK-IN',
                textAlign: TextAlign.center,
                style: tx(12, Tw.gray500, weight: bold),
              ),
            ),
        ],
      ),
    );
  }
}
