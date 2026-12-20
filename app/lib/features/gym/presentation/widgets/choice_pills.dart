import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/motion.dart';

/// A labelled row of tappable pills.
///
/// `multi` turns it into a set: every tap adds or removes that option
/// instead of replacing the selection, which is how muscle groups and
/// workout types work on the website.
class ChoicePills extends StatelessWidget {
  const ChoicePills({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.multi = false,
  });

  final String label;
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final bool multi;

  void _tap(String option) {
    if (!multi) {
      onChanged({option});
      return;
    }
    final next = {...selected};
    // Last one stays put: an empty set cannot be saved, and silently
    // blocking the button is harder to work out than the tap not taking.
    if (next.contains(option) && next.length > 1) {
      next.remove(option);
    } else {
      next.add(option);
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label.toUpperCase(), style: AppType.eyebrow(size: 10.5)),
      const SizedBox(height: 9),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final option in options)
            _Pill(
              label: option,
              on: selected.contains(option),
              onTap: () => _tap(option),
            ),
        ],
      ),
    ],
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = AppColors.primary;
    return PressScale(
      onTap: onTap,
      child: Semantics(
        selected: on,
        button: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: on ? tint.withValues(alpha: 0.15) : Brand.fill05,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: on ? tint.withValues(alpha: 0.7) : AppColors.outline,
            ),
          ),
          child: Text(
            label,
            style: AppType.body(
              13,
              weight: FontWeight.w700,
              color: on ? AppColors.primaryDark : AppColors.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}
