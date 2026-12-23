import 'package:material_ui/material_ui.dart';

import 'tw.dart';

/// How far through a set of pages: a lane per step, filled as they are run.
class StepLanes extends StatelessWidget {
  const StepLanes({super.key, required this.at, required this.of});

  final int at;
  final int of;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < of; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: ColoredBox(
              color: Tw.gray700,
              child: SizedBox(
                height: 6,
                child: AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.centerLeft,
                  widthFactor: i <= at ? 1 : 0,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(color: Tw.indigo500),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}
