import 'package:flutter/scheduler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/motion.dart' show PressScale, stillness;
import 'tw.dart';

/// Pieces for the pages before sign-in, which wear Bebas Neue and DM Sans on
/// a gray-950 page instead of the portal's look.

TextStyle bebas(
  double size,
  Color colour, {
  double tracking = .05,
  double height = 1,
}) => GoogleFonts.bebasNeue(
  fontSize: size,
  color: colour,
  letterSpacing: size * tracking,
  height: height,
);

TextStyle dm(
  double size,
  Color colour, {
  FontWeight weight = FontWeight.w400,
  double tracking = 0,
  double height = 1.5,
}) => GoogleFonts.dmSans(
  fontSize: size,
  color: colour,
  fontWeight: weight,
  letterSpacing: size * tracking,
  height: height,
);

/// Seconds since the page opened, for anything that drifts forever. Stops
/// with reduced motion, and off screen.
class Drift extends StatefulWidget {
  const Drift({super.key, required this.builder, this.child});

  final Widget Function(BuildContext, double seconds, Widget? child) builder;
  final Widget? child;

  @override
  State<Drift> createState() => _DriftState();
}

class _DriftState extends State<Drift> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier(0.0);
  late final Ticker _ticker = createTicker(
    (t) => _time.value = t.inMicroseconds / 1e6,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = stillness(context);
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _time,
    builder: widget.builder,
    child: widget.child,
  );
}

/// Words with a light running through them.
class ShimmerText extends StatelessWidget {
  const ShimmerText(
    this.text, {
    super.key,
    required this.style,
    required this.colours,
    this.seconds = 4,
  });

  final String text;
  final TextStyle style;
  final List<Color> colours;
  final double seconds;

  @override
  Widget build(BuildContext context) => Drift(
    child: Text(text, style: style.copyWith(color: Colors.white)),
    builder: (context, t, child) => ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (box) {
        final shift = (t / seconds) % 1 * box.width * 2;
        return LinearGradient(
          colors: colours,
          tileMode: TileMode.repeated,
        ).createShader(Rect.fromLTWH(-shift, 0, box.width * 2, box.height));
      },
      child: child,
    ),
  );
}

/// The strip of words that slides along under the header.
class Marquee extends StatelessWidget {
  const Marquee(
    this.items, {
    super.key,
    required this.style,
    required this.dot,
    this.seconds = 20,
    this.gap = 48,
  });

  final List<String> items;
  final TextStyle style;
  final Color dot;
  final double seconds;
  final double gap;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRect(
      // Wider than the phone, and as tall as its own line of words.
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Drift(
          builder: (context, t, child) => FractionalTranslation(
            translation: Offset(-.5 * ((t / seconds) % 1), 0),
            child: child,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in [...items, ...items]) ...[
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 12),
                Text(item.toUpperCase(), style: style),
                SizedBox(width: gap),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Rises and fades in, [delay] milliseconds after the page opens.
class FadeUp extends StatelessWidget {
  const FadeUp({super.key, required this.child, this.delay = 0});

  final Widget child;
  final int delay;

  @override
  Widget build(BuildContext context) {
    final total = delay + 800;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: stillness(context) ? 1 : 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.ease),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 30 * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}

/// A solid or outlined button in the public pages' type.
class PublicButton extends StatelessWidget {
  const PublicButton(
    this.label, {
    super.key,
    required this.onTap,
    this.fill,
    this.colour = Colors.white,
    this.border,
    this.radius = 16,
    this.wide = false,
    this.busy = false,
    this.weight = semibold,
    this.padding = const EdgeInsets.symmetric(horizontal: 32, vertical: 17),
    this.gradient,
    this.tracking = 0,
  });

  final String label;
  final VoidCallback? onTap;
  final Color? fill;
  final Color colour;
  final Color? border;
  final double radius;
  final bool wide;
  final bool busy;
  final FontWeight weight;
  final EdgeInsets padding;
  final Gradient? gradient;
  final double tracking;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null && !busy,
    label: label,
    excludeSemantics: true,
    onTap: busy ? null : onTap,
    child: PressScale(
      enabled: onTap != null && !busy,
      scale: .97,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: busy ? null : onTap,
        child: Opacity(
          opacity: busy ? .7 : 1,
          child: Container(
            width: wide ? double.infinity : null,
            padding: padding,
            decoration: BoxDecoration(
              color: fill,
              gradient: gradient,
              borderRadius: BorderRadius.circular(radius),
              border: border == null ? null : Border.all(color: border!),
            ),
            child: Row(
              mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy) ...[
                  SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colour,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: dm(14, colour, weight: weight, tracking: tracking),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A text box on the public pages.
class PublicInput extends StatelessWidget {
  const PublicInput({
    super.key,
    required this.controller,
    required this.hint,
    this.focus = Tw.blue500,
    this.fill = Tw.gray900,
    this.obscure = false,
    this.autofocus = false,
    this.keyboard,
    this.capitals = TextCapitalization.none,
    this.action,
    this.onSubmitted,
    this.onChanged,
    this.autofill,
    this.radius = 16,
    this.pad = 16,
  });

  final TextEditingController controller;
  final String hint;
  final Color focus;
  final Color fill;
  final bool obscure;
  final bool autofocus;
  final TextInputType? keyboard;
  final TextCapitalization capitals;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofill;
  final double radius;
  final double pad;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder edge(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: c),
    );
    final quiet = Colors.white.withValues(alpha: .1);
    return TextField(
      controller: controller,
      obscureText: obscure,
      autofocus: autofocus,
      keyboardType: keyboard,
      textCapitalization: capitals,
      textInputAction: action,
      autocorrect: false,
      enableSuggestions: !obscure,
      autofillHints: autofill,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      cursorColor: focus,
      style: dm(15, Colors.white, height: 1.35),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: dm(14, Tw.gray500, height: 1.35),
        isDense: true,
        filled: true,
        fillColor: fill,
        contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: pad),
        border: edge(quiet),
        enabledBorder: edge(quiet),
        focusedBorder: edge(focus.withValues(alpha: .6)),
      ),
    );
  }
}

/// What went wrong, in red under a form.
class PublicError extends StatelessWidget {
  const PublicError(this.text, {super.key, this.colour = Tw.red400});

  final String text;
  final Color colour;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colour.withValues(alpha: .25)),
      ),
      child: Text(text, style: dm(14, colour)),
    ),
  );
}
