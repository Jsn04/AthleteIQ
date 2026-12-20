import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'controls.dart';
import 'empty_state.dart';

/// What a screen shows when the load failed.
///
/// Deliberately the same shape as [EmptyState]. A coach who cannot reach the
/// backend and a coach who has not added anyone yet are both looking at a
/// screen with nothing on it, and the only thing that matters is which of
/// the two it is and what to press next.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    this.title = 'Could not load this',
    this.message = 'Check your internet connection and try again.',
    this.onRetry,
    this.icon = Icons.cloud_off_rounded,
  });

  /// Say what failed, not that something did: "Could not load the squad".
  final String title;
  final String message;
  final IconData icon;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: icon,
    tint: AppColors.danger,
    title: title,
    message: message,
    action: onRetry == null
        ? null
        : SizedBox(
            width: 190,
            child: BusyButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              onPressed: onRetry!,
            ),
          ),
  );
}

/// A single shimmering block, shaped like the thing that is still loading.
///
/// Placeholder *text* was the old approach here and it was worse than
/// nothing: "Reading the last two weeks…" sat in the slot where an athlete's
/// verdict goes, so for a second or two every athlete appeared to have been
/// assessed and found unremarkable.
class Skeleton extends StatefulWidget {
  const Skeleton({
    super.key,
    required this.width,
    required this.height,
    this.radius = 6,
    this.circle = false,
  });

  const Skeleton.circle(double size, {Key? key})
    : this(key: key, width: size, height: size, circle: true);

  /// A line of text. [width] can be fractional via [Skeleton.line].
  const Skeleton.line({Key? key, required double width, double height = 11})
    : this(key: key, width: width, height: height, radius: 5);

  final double width, height, radius;
  final bool circle;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) {
      // A band of slightly lighter grey travelling left to right. Kept to a
      // few percent of white: on a near-black page anything stronger reads
      // as content rather than as an absence of it.
      final t = _c.value;
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: widget.circle
              ? null
              : BorderRadius.circular(widget.radius),
          shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
          gradient: LinearGradient(
            begin: Alignment(-1 - 2 * (1 - t), 0),
            end: Alignment(1 + 2 * t, 0),
            colors: [Brand.fill02, Brand.fill08, Brand.fill02],
            stops: const [0.35, 0.5, 0.65],
          ),
        ),
      );
    },
  );
}

/// The squad and roster rows while they load: an avatar, two lines and a
/// pill, in the same places the real row puts them.
class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key, this.trailing = true});

  final bool trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.sm),
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 15, 16, 15),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        children: [
          const Skeleton.circle(42),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton.line(width: 104, height: 13),
                SizedBox(height: 8),
                Skeleton.line(width: 168),
              ],
            ),
          ),
          if (trailing) ...[
            const SizedBox(width: 12),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Skeleton(width: 34, height: 19),
                SizedBox(height: 7),
                Skeleton.line(width: 52, height: 9),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

/// A few [SkeletonRow]s. Six fills a phone without implying how many there
/// really are.
///
/// Distinct from [SkeletonList] in motion.dart, which draws plain blocks of
/// a given height. Use that one where the shape does not matter and this
/// one for the squad and roster lists, where the placeholder should sit
/// exactly where the avatar, the name and the score are about to.
class SkeletonRows extends StatelessWidget {
  const SkeletonRows({super.key, this.count = 6, this.trailing = true});

  final int count;
  final bool trailing;

  @override
  Widget build(BuildContext context) => Column(
    children: [for (var i = 0; i < count; i++) SkeletonRow(trailing: trailing)],
  );
}
