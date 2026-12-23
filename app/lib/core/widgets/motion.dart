import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Small motion helpers: list entrance, press feedback, counting numbers and
/// the skeletons shown while data loads.

/// Fades and slides a list item in. Later items start a little later, capped,
/// so a sixty-athlete squad is not still animating a second and a half later.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  static const _step = 45; // ms between items
  static const _maxDelayed = 7;
  static const _run = 320; // ms per item

  late final AnimationController _c;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final delay = widget.index.clamp(0, _maxDelayed) * _step;
    final total = delay + _run;
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: total),
    )..forward();
    _t = CurvedAnimation(
      parent: _c,
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    builder: (context, child) => Opacity(
      opacity: _t.value.clamp(0, 1),
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - _t.value)),
        child: child,
      ),
    ),
    child: widget.child,
  );
}

/// True when the phone is set to reduce motion.
///
/// Everything in the app that moves on its own checks this and shows
/// its finished state instead. A looping ticker or a carousel that
/// advances by itself is the kind of thing the setting exists for.
bool stillness(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Shrinks its child slightly while pressed, for a tactile feel.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.onTap,
    this.onLongPress,
    this.haptic = HapticFeedback.selectionClick,
    this.scale = 0.97,
  });

  final Widget child;
  final bool enabled;

  /// Handling the tap here rather than wrapping this in a GestureDetector
  /// keeps the press state and the tap on the same widget, so every
  /// tappable thing gets the same feel and the same haptic for free.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// How far it presses. 0.98 for a flat themed button, where the ink
  /// ripple carries the feedback and a deeper squash reads as a toy.
  final double scale;

  /// What the tap feels like. Pass HapticFeedback.mediumImpact for a
  /// primary action, or null for none.
  final VoidCallback? haptic;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (widget.enabled && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final scale = AnimatedScale(
      scale: _down ? widget.scale : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: widget.child,
    );
    if (widget.onTap == null && widget.onLongPress == null) {
      return Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: scale,
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap == null
          ? null
          : () {
              widget.haptic?.call();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              HapticFeedback.mediumImpact();
              widget.onLongPress!();
            },
      child: scale,
    );
  }
}

/// Counts a number up when it first appears, and again whenever it changes.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({
    super.key,
    required this.value,
    required this.builder,
    this.duration = const Duration(milliseconds: 650),
  });

  final num value;
  final Widget Function(BuildContext, num) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value.toDouble()),
    duration: duration,
    curve: Curves.easeOutCubic,
    builder: (context, v, _) => builder(context, v),
  );
}

/// A soft pulse, for anything that is live: a recording dot, the splash mark.
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.child, this.min = 0.55});

  final Widget child;
  final double min;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(
      begin: widget.min,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
    child: widget.child,
  );
}

/// A softly pulsing block used to sketch content while it loads.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = 8});

  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: Color.lerp(AppColors.field, AppColors.outline, _c.value),
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    ),
  );
}

/// A few skeleton rows, shaped like the list they stand in for.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.rows = 5, this.height = 74});

  final int rows;
  final double height;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < rows; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SkeletonBox(height: height, radius: 18),
        ),
    ],
  );
}

/// A dot that breathes, with a word beside it. Says the screen is connected
/// and current, which on a page of cached numbers is not otherwise knowable.
class LivePill extends StatefulWidget {
  const LivePill({super.key, this.label = 'LIVE', this.at});

  final String label;

  /// When the data on screen was last fetched.
  final DateTime? at;

  @override
  State<LivePill> createState() => _LivePillState();
}

class _LivePillState extends State<LivePill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String get _ago {
    final at = widget.at;
    if (at == null) return '';
    final mins = DateTime.now().difference(at).inMinutes;
    if (mins < 1) return ' · just now';
    if (mins < 60) return ' · ${mins}m ago';
    return ' · ${(mins / 60).floor()}h ago';
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
    decoration: BoxDecoration(
      color: AppColors.success.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.success.withValues(alpha: 0.28)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 10,
          height: 10,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(painter: _PingPainter(_c.value)),
          ),
        ),
        const SizedBox(width: 7),
        Text(
          '${widget.label}$_ago',
          style: AppType.eyebrow(size: 9, color: AppColors.success),
        ),
      ],
    ),
  );
}

class _PingPainter extends CustomPainter {
  _PingPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    // A ring that expands and fades, then a solid dot that stays put.
    canvas.drawCircle(
      centre,
      2.5 + 2.5 * Curves.easeOut.transform(t),
      Paint()..color = AppColors.success.withValues(alpha: 0.55 * (1 - t)),
    );
    canvas.drawCircle(centre, 2.6, Paint()..color = AppColors.success);
  }

  @override
  bool shouldRepaint(_PingPainter old) => old.t != t;
}

/// Paints its child in the website's indigo → violet → blue gradient.
///
/// Deliberately hard to use by accident: the gradient is the brand's one
/// loud move, and it only reads as one while it stays rare. Two or three
/// per screen, on the hero number and the title, never on body text.
class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (bounds) => AppColors.brandGradient.createShader(
      Rect.fromLTWH(0, 0, bounds.width, bounds.height),
    ),
    child: Text(text, style: style),
  );
}

/// Bobs its child up and down a few pixels, forever.
///
/// Used once, on the "scroll to learn more" hint: a still arrow at the
/// bottom of a screen that fits exactly does not read as an invitation.
class Bob extends StatefulWidget {
  const Bob({super.key, required this.child});

  final Widget child;

  @override
  State<Bob> createState() => _BobState();
}

class _BobState extends State<Bob> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (stillness(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, Curves.easeInOut.transform(_c.value) * 5 - 2.5),
        child: child,
      ),
      child: widget.child,
    );
  }
}
