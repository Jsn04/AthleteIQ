import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

/// Small motion helpers: list entrance, press feedback and a slow pulse.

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

/// A soft pulse, for the splash mark.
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
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    stillness(context) ? _c.stop() : _c.repeat(reverse: true);
  }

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
