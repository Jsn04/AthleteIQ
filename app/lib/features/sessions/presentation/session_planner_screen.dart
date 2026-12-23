import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../squad/application/squad_providers.dart';

const _focusOptions = [
  ('Technical', Icons.sports_soccer_rounded),
  ('Tactical', Icons.schema_rounded),
  ('Strength', Icons.fitness_center_rounded),
  ('Speed', Icons.speed_rounded),
  ('Endurance', Icons.timer_rounded),
  ('Recovery', Icons.self_improvement_rounded),
];

const _proximityOptions = [
  'No match soon',
  'Match this week',
  'Match tomorrow',
];

/// Asks the backend to write today's session around the squad's readiness.
/// If the average is low enough the server refuses to write a hard session
/// and sends a recovery plan instead — that refusal is the feature, so the
/// screen shows it rather than hiding it.
class SessionPlannerScreen extends ConsumerStatefulWidget {
  const SessionPlannerScreen({super.key});

  @override
  ConsumerState<SessionPlannerScreen> createState() =>
      _SessionPlannerScreenState();
}

class _SessionPlannerScreenState extends ConsumerState<SessionPlannerScreen> {
  String _focus = _focusOptions.first.$1;
  int _duration = 60;
  String _proximity = _proximityOptions.first;
  final _area = TextEditingController();
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _plan;

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiProvider).post(
        '/session-planner/generate',
        {
          'academy_id': session.academyId,
          'coach_input': {
            'focus': _focus,
            'duration': _duration,
            'academy_type': session.academyType,
            if (_area.text.trim().isNotEmpty)
              'specific_area': _area.text.trim(),
            // Only sport academies are asked about fixtures.
            if (!session.isGym) 'match_proximity': _proximity,
          },
        },
      );
      if (res is Map && res['status'] == 'success' && res['plan'] is Map) {
        setState(() => _plan = Map<String, dynamic>.from(res['plan'] as Map));
      } else {
        setState(
          () => _error =
              (res is Map ? res['message'] : null)?.toString() ??
              'Could not build a plan right now.',
        );
      }
    } on ApiException catch (e) {
      setState(
        () => _error = e.isRateLimited
            ? 'The planner is rate-limited right now. Try again in a minute.'
            : e.message,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final split = ref.watch(squadSplitProvider);

    return AppScaffold(
      header: const AppHeader(
        title: 'Plan a session',
        eyebrow: 'Built on today',
      ),
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, navInset(context)),
        children: [
          FadeSlideIn(
            child: AppSurface(
              child: Row(
                children: [
                  Icon(
                    Icons.insights_rounded,
                    color: AppColors.primaryDark,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      split.average == 0
                          ? 'No readiness data yet — the plan will be generic '
                                'until the squad starts checking in.'
                          : 'Squad average readiness is ${split.average}. '
                                'The plan is written around that.',
                      style: AppType.body(13),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SectionTitle('Focus'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _focusOptions)
                ChoiceChip(
                  avatar: Icon(
                    f.$2,
                    size: 15,
                    color: _focus == f.$1 ? Colors.white : AppColors.inkMuted,
                  ),
                  label: Text(f.$1),
                  selected: _focus == f.$1,
                  onSelected: (_) => setState(() => _focus = f.$1),
                ),
            ],
          ),
          const SectionTitle('Shape'),
          AppSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StepperRow(
                  label: 'Session length',
                  value: _duration,
                  step: 15,
                  min: 30,
                  max: 180,
                  suffix: 'min',
                  onChanged: (v) => setState(() => _duration = v),
                ),
                if (session?.isGym != true) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Next fixture',
                    style: AppType.body(
                      15,
                      weight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in _proximityOptions)
                        ChoiceChip(
                          label: Text(p),
                          selected: _proximity == p,
                          onSelected: (_) => setState(() => _proximity = p),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: _area,
                  style: AppType.body(14, color: AppColors.ink),
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Anything specific? (e.g. posterior chain)',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Build the session',
            icon: Icons.event_note_rounded,
            busy: _busy,
            onTap: _generate,
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            NoticeBox(message: _error!),
          ],
          if (_plan != null) ...[
            const SizedBox(height: 10),
            _PlanView(plan: _plan!),
          ],
        ],
      ),
    );
  }
}

class _PlanView extends StatelessWidget {
  const _PlanView({required this.plan});

  final Map<String, dynamic> plan;

  @override
  Widget build(BuildContext context) {
    final blocks =
        (plan['blocks'] as List?)?.whereType<Map>().toList() ?? const [];
    final warning = (plan['warning'] ?? '').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Your session'),
        if (warning.isNotEmpty) ...[
          NoticeBox(
            icon: Icons.shield_rounded,
            color: AppColors.warning,
            message: warning,
          ),
          const SizedBox(height: 12),
        ],
        AppSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (plan['session_title'] ?? 'Session').toString().toUpperCase(),
                style: AppType.display(24),
              ),
              const SizedBox(height: 8),
              if ((plan['intensity_level'] ?? '').toString().isNotEmpty)
                SoftPill(label: plan['intensity_level'].toString()),
              if ((plan['coach_note'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  plan['coach_note'].toString(),
                  style: AppType.body(13.5, color: AppColors.ink),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < blocks.length; i++)
          FadeSlideIn(
            index: i,
            child: _BlockCard(block: blocks[i], index: i + 1),
          ),
      ],
    );
  }
}

class _BlockCard extends StatelessWidget {
  const _BlockCard({required this.block, required this.index});

  final Map block;
  final int index;

  @override
  Widget build(BuildContext context) {
    final drills =
        (block['drills'] as List?)?.whereType<Map>().toList() ?? const [];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '$index',
                    style: AppType.numeral(15, color: AppColors.primaryDark),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    (block['name'] ?? 'Block').toString().toUpperCase(),
                    style: AppType.display(18),
                  ),
                ),
                Text(
                  '${block['duration_min'] ?? '—'} MIN',
                  style: AppType.eyebrow(size: 10),
                ),
              ],
            ),
            if ((block['objective'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(block['objective'].toString(), style: AppType.body(13)),
            ],
            for (final d in drills) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.field,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (d['name'] ?? '').toString(),
                            style: AppType.body(
                              13.5,
                              weight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        if (d['duration_min'] != null)
                          Text(
                            '${d['duration_min']} min',
                            style: AppType.eyebrow(size: 10),
                          ),
                      ],
                    ),
                    if ((d['setup'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(d['setup'].toString(), style: AppType.body(12.5)),
                    ],
                    if ((d['coaching_cue'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.campaign_rounded,
                            size: 14,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              d['coaching_cue'].toString(),
                              style: AppType.body(
                                12.5,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
