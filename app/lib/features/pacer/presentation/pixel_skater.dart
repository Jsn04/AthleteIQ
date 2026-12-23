import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/motion.dart' show stillness;

/// Pacer himself: the website's block skater, on the same 14 x 24 grid.
/// Heights count up from the ground, x runs forwards from his middle, and he
/// looks left, into the page.
class PixelSkater extends StatefulWidget {
  const PixelSkater({super.key, this.block = 2, this.head = false});

  final double block;

  /// Only his head, for small badges. It keeps still.
  final bool head;

  @override
  State<PixelSkater> createState() => _PixelSkaterState();
}

class _PixelSkaterState extends State<PixelSkater> {
  // Shared, so he carries on breathing across a page change.
  static int _tick = 0;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = widget.head || stillness(context);
    if (still) {
      _timer?.cancel();
      _timer = null;
    } else {
      // Six small steps a second, like an old game.
      _timer ??= Timer.periodic(const Duration(milliseconds: 170), (_) {
        if (TickerMode.valuesOf(context).enabled) setState(() => _tick++);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hello = _tick % 90;
    return CustomPaint(
      size: Size(14 * widget.block, (widget.head ? 9 : 24) * widget.block),
      painter: widget.head
          ? const _Skater(frame: 0, wave: false, blink: false)
          : _Skater(
              frame: _tick,
              wave: hello >= 3 && hello < 13,
              blink: _tick > 0 && _tick % 19 == 0,
            ),
    );
  }
}

class _Skater extends CustomPainter {
  const _Skater({required this.frame, required this.wave, required this.blink});

  final int frame;
  final bool wave, blink;

  static const _helmet = Color(0xFF6366F1);
  static const _deep = Color(0xFF4338CA);
  static const _visor = Color(0xFF0B1020);
  static const _kit = Color(0xFFE0E7FF);
  static const _shade = Color(0xFFA5B4FC);
  static const _far = Color(0xFF6B74A8);
  static const _boot = Color(0xFFEEF2FF);
  static const _sole = Color(0xFF1E1B4B);
  static const _wheel = Color(0xFF818CF8);
  static const _white = Color(0xFFFFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    final b = size.width / 14;
    canvas.clipRect(Offset.zero & size);
    void r(num x, num y, num w, num h, Color c) => canvas.drawRect(
      Rect.fromLTWH((7 - x - w) * b, (23 - y - h) * b, w * b, h * b),
      Paint()
        ..color = c
        ..isAntiAlias = false,
    );

    final low = frame % 8 > 3 ? 1 : 0; // breathing
    final body = 8 - low, head = 14 - low;
    void boot(int x) {
      r(x - 2, 3, 3, 2, _boot);
      r(x - 2, 2, 5, 1, _boot);
      r(x - 2, 2, 1, 3, _shade);
      r(x - 2, 1, 5, 1, _sole);
      for (final w in const [-2, 0, 2]) {
        r(x + w, 0, 1, 1, _wheel);
      }
    }

    void leg(int hip, int x, Color c) {
      final n = (body - 5).clamp(1, 99);
      final step = ((hip - x + 2).abs() / n).ceil() - 1;
      final w = 3 + (step < 0 ? 0 : step);
      for (var i = 0; i < n; i++) {
        final at = x - 2 + ((hip - x + 2) * (i + .5)) / n;
        r((at + .5).floor() - (hip < x ? w - 3 : 0), 5 + i, w, 1, c);
      }
    }

    if (wave) {
      final s = frame % 2;
      r(4, body + 3, 3, 2, _shade);
      r(5 + s, body + 5, 2, 4, _shade);
      r(5 + s, body + 9, 2, 1, _boot);
    }
    leg(-4, -3, _far);
    boot(-3);
    leg(0, 3, _shade);
    boot(3);
    r(-4, body, 8, 6, _kit);
    r(-4, body, 2, 6, _shade);
    r(-5, head, 10, 7, _helmet);
    r(-4, head + 7, 8, 1, _helmet);
    r(-5, head, 2, 7, _deep);
    r(-4, head + 7, 1, 1, _deep);
    r(-3, head + 5, 7, 1, _white);
    r(0, head + 1, 5, 4, _visor);
    for (final e in const [1, 3]) {
      r(e, head + 2, 1, blink ? 1 : 2, _white);
    }
    r(-1, body + 1, 2, 4, _white);
  }

  @override
  bool shouldRepaint(_Skater old) =>
      old.frame != frame || old.wave != wave || old.blink != blink;
}
