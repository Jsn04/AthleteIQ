import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/controls.dart';
import 'widgets/metric_slider_card.dart';

enum ChangeKind { up, down, same, first }

/// How today's number compares with the last check-in. Pure, so the labels
/// can be tested without drawing anything.
({String text, ChangeKind kind}) checkinChange(int today, int? before) {
  if (before == null) return (text: 'First sync', kind: ChangeKind.first);
  final diff = today - before;
  if (diff > 0) return (text: '+$diff', kind: ChangeKind.up);
  // A real minus sign, not a hyphen, so "−1" lines up with "+1".
  if (diff < 0) return (text: '−${-diff}', kind: ChangeKind.down);
  return (text: '0', kind: ChangeKind.same);
}

Color _changeColour(ChangeKind kind) => switch (kind) {
  ChangeKind.up => const Color(0xFF4ADE80),
  ChangeKind.down => const Color(0xFFF87171),
  ChangeKind.same || ChangeKind.first => const Color(0xFF6B7280),
};

/// What the athlete sees once today is answered: the numbers they gave, how
/// each moved since the last check-in, and the coach note if the server
/// wrote one. Shown straight after submitting, and again whenever they open
/// the check-in on a day they have already done.
class CheckinResultView extends StatelessWidget {
  const CheckinResultView({
    super.key,
    required this.firstName,
    required this.today,
    required this.previous,
    required this.onDone,
    this.aiMessage = '',
    this.aiLabel = 'AI coach',
    this.queued = false,
    this.onEdit,
  });

  final String firstName;

  /// Today's four answers, keyed by metric.
  final Map<String, int> today;

  /// The last check-in before today, or null on a first sync.
  final Map<String, dynamic>? previous;
  final String aiMessage;
  final String aiLabel;

  /// True when there was no signal and the answers are only on this phone.
  final bool queued;
  final VoidCallback onDone;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 384),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    size: 56,
                    color: AppColors.success,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Submitted!',
                    textAlign: TextAlign.center,
                    style: AppType.body(
                      30,
                      weight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    firstName.isEmpty
                        ? "Here's how today compares to yesterday"
                        : "Hey $firstName, here's how today compares "
                              'to yesterday',
                    textAlign: TextAlign.center,
                    style: AppType.body(14, color: AppColors.inkMuted),
                  ),
                  if (queued) ...[
                    const SizedBox(height: 10),
                    Text(
                      'No signal right now. It is saved on this phone and '
                      'will send itself when you are back online.',
                      textAlign: TextAlign.center,
                      style: AppType.body(13, color: AppColors.warning),
                    ),
                  ],
                  const SizedBox(height: 24),
                  _table(),
                  if (aiMessage.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _note(),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrimaryButton(label: 'Done', onTap: onDone),
            if (onEdit != null)
              TextButton(
                onPressed: onEdit,
                child: const Text("Edit today's check-in"),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _table() => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF1F2937),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF374151)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              for (final (i, h) in const ['Metric', 'Today', 'Change'].indexed)
                Expanded(
                  child: Text(
                    h,
                    textAlign: switch (i) {
                      0 => TextAlign.left,
                      1 => TextAlign.center,
                      _ => TextAlign.right,
                    },
                    style: AppType.body(
                      11,
                      weight: FontWeight.w700,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          for (final m in Metric.all)
            Padding(padding: const EdgeInsets.only(bottom: 16), child: _row(m)),
        ],
      ),
    ),
  );

  Widget _row(Metric m) {
    final now = today[m.key] ?? 0;
    final before = (previous?[m.key] as num?)?.round();
    final change = checkinChange(now, before);
    return Row(
      children: [
        Expanded(
          child: Text(
            m.label,
            style: AppType.body(
              13,
              weight: FontWeight.w600,
              color: const Color(0xFF9CA3AF),
            ),
          ),
        ),
        Expanded(
          child: Text(
            '$now',
            textAlign: TextAlign.center,
            style: AppType.body(
              24,
              weight: FontWeight.w800,
              color: kCheckinColours[m.key] ?? m.colour,
            ),
          ),
        ),
        Expanded(
          child: Text(
            change.text,
            textAlign: TextAlign.right,
            style: AppType.body(
              13,
              weight: FontWeight.w700,
              color: _changeColour(change.kind),
            ),
          ),
        ),
      ],
    );
  }

  Widget _note() => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF3B82F6).withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: const Color(0xFF3B82F6).withValues(alpha: 0.20),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            aiLabel,
            style: AppType.body(
              12,
              weight: FontWeight.w700,
              color: const Color(0xFF60A5FA),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '"$aiMessage"',
            style: AppType.body(
              14,
              color: AppColors.ink,
            ).copyWith(fontStyle: FontStyle.italic, height: 1.45),
          ),
        ],
      ),
    ),
  );
}
