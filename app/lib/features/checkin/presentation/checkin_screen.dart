import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../application/checkin_providers.dart';
import '../data/checkin.dart';
import '../data/checkin_repository.dart';
import 'done_screen.dart';
import 'widgets/metric_slider_card.dart';

const _blue400 = Color(0xFF60A5FA);
const _blue600 = Color(0xFF2563EB);

/// The daily check-in, laid out like the website's page: four sliders and
/// an optional note, then a comparison with yesterday once it is sent.
class CheckInScreen extends ConsumerStatefulWidget {
  const CheckInScreen({super.key});

  @override
  ConsumerState<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends ConsumerState<CheckInScreen> {
  final _values = {for (final m in Metric.all) m.key: 5};
  final _notes = TextEditingController();
  bool _busy = false;
  bool _editing = false;
  String? _error;

  /// Set once this visit has sent a check-in, so the result shows at once.
  Map<String, int>? _sent;
  bool _queued = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final session = ref.read(sessionProvider);
    if (session == null || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(checkinRepositoryProvider)
          .submit(
            Checkin(
              athleteName: session.athleteName,
              energy: _values['energy']!,
              sleep: _values['sleep']!,
              soreness: _values['soreness']!,
              mood: _values['mood']!,
              notes: _notes.text.trim(),
              takenAt: DateTime.now(),
            ),
            session.academyId,
          );
      ref.invalidate(doneTodayProvider);
      ref.invalidate(myStatusProvider);
      // The result wants yesterday's numbers and the coach note, both of
      // which come with the status. A failure here must not undo a
      // check-in that has already gone through.
      try {
        await ref.read(myStatusProvider.future);
      } catch (_) {}
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() {
        _sent = Map.of(_values);
        _queued = result == SubmitResult.queued;
        _editing = false;
      });
    } on ApiException catch (e) {
      setState(
        () => _error = e.isPaymentRequired
            ? "Your academy's plan has lapsed. Ask your coach to renew."
            : e.message,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startEditing(Map<String, dynamic> today) {
    for (final m in Metric.all) {
      _values[m.key] = ((today[m.key] as num?)?.round() ?? 5).clamp(1, 10);
    }
    _notes.text = (today['notes'] ?? '').toString();
    setState(() {
      _editing = true;
      _sent = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final status = ref.watch(myStatusProvider).value;
    final doneToday = ref.watch(doneTodayProvider);
    final first = Fmt.firstName(session?.athleteName ?? '');
    final aiLabel = (session?.isGym ?? false) ? 'AI trainer' : 'AI coach';

    final today = status?.today;
    final showResult =
        !_editing &&
        (_sent != null || (doneToday.value == true && today != null));

    if (showResult) {
      final shown =
          _sent ??
          {
            for (final m in Metric.all)
              m.key: ((today![m.key] as num?)?.round() ?? 0),
          };
      final message = Fmt.prose(status?.insights['athlete_message']);
      return AppScaffold(
        child: CheckinResultView(
          firstName: first,
          today: shown,
          previous: status?.previous,
          aiMessage: message == 'No data yet' ? '' : message,
          aiLabel: aiLabel,
          queued: _queued,
          onDone: () => context.go(AppRoutes.home),
          onEdit: today == null || _queued ? null : () => _startEditing(today),
        ),
      );
    }

    return AppScaffold(
      bottomBar: BottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ErrorBox(message: _error!),
              ),
            PrimaryButton(
              label: 'Submit check-in',
              busyLabel: 'Submitting…',
              busy: _busy,
              colour: _blue600,
              height: 56,
              onTap: _submit,
            ),
          ],
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        children: [
          _Header(firstName: first, sport: session?.sport ?? ''),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, c) {
              final two = c.maxWidth >= 560;
              final cards = [
                for (final m in Metric.all)
                  MetricSliderCard(
                    metric: m,
                    value: _values[m.key]!,
                    onChanged: (v) => setState(() => _values[m.key] = v),
                  ),
              ];
              if (!two) {
                return Column(
                  children: [
                    for (final card in cards) ...[
                      card,
                      const SizedBox(height: 10),
                    ],
                  ],
                );
              }
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final card in cards)
                    SizedBox(width: (c.maxWidth - 10) / 2, child: card),
                ],
              );
            },
          ),
          const SizedBox(height: 4),
          _NotesCard(controller: _notes),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.firstName, required this.sport});

  final String firstName;
  final String sport;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: _blue400.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: _blue400.withValues(alpha: 0.20)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PulseDot(animate: !stillness(context)),
            const SizedBox(width: 7),
            Text(
              'Daily check-in',
              style: AppType.body(12, weight: FontWeight.w700, color: _blue400),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'How are you '),
            TextSpan(
              text: 'feeling',
              style: TextStyle(color: _blue400),
            ),
            const TextSpan(text: '?'),
          ],
        ),
        style: AppType.body(
          30,
          weight: FontWeight.w800,
          color: AppColors.ink,
        ).copyWith(height: 1.1, letterSpacing: -0.6),
      ),
      const SizedBox(height: 8),
      Text.rich(
        TextSpan(
          children: [
            TextSpan(text: firstName.isEmpty ? 'Hey' : 'Hey $firstName'),
            if (sport.isNotEmpty)
              TextSpan(
                text: '  ·  ${sport.toUpperCase()}',
                style: AppType.body(
                  11,
                  weight: FontWeight.w700,
                  color: const Color(0xFF4B5563),
                ).copyWith(letterSpacing: 1.2),
              ),
          ],
        ),
        style: AppType.body(14, color: AppColors.inkMuted),
      ),
    ],
  );
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.animate});

  final bool animate;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_PulseDot old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.animate && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => Opacity(
      opacity: widget.animate ? 1 - 0.55 * _c.value : 1,
      child: Container(
        width: 6,
        height: 6,
        decoration: const BoxDecoration(
          color: _blue400,
          shape: BoxShape.circle,
        ),
      ),
    ),
  );
}

class _NotesCard extends StatelessWidget {
  const _NotesCard({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF1F2937).withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF374151).withValues(alpha: 0.7)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Anything else? '),
                TextSpan(
                  text: '(optional)',
                  style: TextStyle(
                    color: const Color(0xFF4B5563),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            style: AppType.body(
              14,
              weight: FontWeight.w700,
              color: const Color(0xFFD1D5DB),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            style: AppType.body(14, color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Injuries, concerns, or comments…',
              hintStyle: AppType.body(14, color: const Color(0xFF4B5563)),
              filled: true,
              fillColor: const Color(0xFF111827),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: _edge(const Color(0xFF374151)),
              enabledBorder: _edge(const Color(0xFF374151)),
              focusedBorder: _edge(
                const Color(0xFF3B82F6).withValues(alpha: 0.6),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  OutlineInputBorder _edge(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c),
  );
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFEF4444).withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: const Color(0xFFEF4444).withValues(alpha: 0.20),
      ),
    ),
    child: Text(
      message,
      style: AppType.body(
        14,
        weight: FontWeight.w700,
        color: const Color(0xFFF87171),
      ),
    ),
  );
}
