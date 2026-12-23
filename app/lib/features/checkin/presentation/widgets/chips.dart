import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/web/web_kit.dart';
import '../../../../core/widgets/motion.dart' show stillness;

/// Small on/off choices. [picked] holds the chosen ones.
class ToggleChips extends StatelessWidget {
  const ToggleChips({
    super.key,
    required this.options,
    required this.picked,
    required this.onToggle,
  });

  final List<String> options;
  final Set<String> picked;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in options)
        Semantics(
          selected: picked.contains(o),
          child: WebButton(
            o,
            onTap: () {
              HapticFeedback.selectionClick();
              onToggle(o);
            },
            fill: picked.contains(o) ? Tw.blue600 : const Color(0x99111827),
            border: picked.contains(o) ? Tw.blue500 : Tw.gray700,
            colour: picked.contains(o) ? Colors.white : Tw.gray300,
            radius: 99,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
        ),
    ],
  );
}

/// Something that turns up in the middle of a page: it opens a gap and
/// settles into it.
class DropIn extends StatelessWidget {
  const DropIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: stillness(context) ? 0 : 220),
    curve: Curves.easeOut,
    child: child,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, -8 * (1 - t)), child: child),
    ),
  );
}
