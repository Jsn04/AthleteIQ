import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Shakes its child from side to side when a password is refused.
///
/// A red line under a field is read; a shake is felt. For the one thing an
/// athlete gets wrong most often — the password their coach gave them — it
/// is worth both. Trigger with a GlobalKey: `key.currentState?.shake()`.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.child});

  final Widget child;

  @override
  State<Shake> createState() => ShakeState();
}

class ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  void shake() {
    HapticFeedback.heavyImpact();
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) => Transform.translate(
      // Three quick swings that fade out.
      offset: Offset(math.sin(_c.value * math.pi * 6) * 10 * (1 - _c.value), 0),
      child: child,
    ),
    child: widget.child,
  );
}
