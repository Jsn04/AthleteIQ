import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/motion.dart' show PressScale, stillness;
import 'reveal.dart';
import 'tw.dart';

export 'page.dart';
export 'reveal.dart';
export 'tw.dart';

/// The pieces every page is built from.

class Gap extends StatelessWidget {
  const Gap(this.size, {super.key});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(height: size, width: size);
}

/// A soft rounded surface. In light mode a faint shadow lifts it off the
/// page; in the dark a hairline does.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.colour,
    this.border,
    this.radius = 22,
    this.onTap,
    this.dashed = false,
  }) : _inset = false;

  /// A quieter box inside a card.
  const AppCard.inset({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.colour,
    this.border,
    this.radius = 16,
    this.onTap,
    this.dashed = false,
  }) : _inset = true;

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? colour;
  final Color? border;
  final double radius;
  final VoidCallback? onTap;
  final bool dashed;
  final bool _inset;

  @override
  Widget build(BuildContext context) {
    final fill = colour ?? (_inset ? Tw.gray850 : Tw.gray800);
    final line = border ?? (_inset || !Look.isDark ? null : Tw.gray700);
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: dashed || line == null ? null : Border.all(color: line),
        boxShadow: _inset || fill.a < 1 || Look.isDark
            ? null
            : [
                BoxShadow(
                  color: Look.on.shadow,
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: child,
    );
    final drawn = dashed
        ? CustomPaint(
            foregroundPainter: _Dashes(border ?? Tw.gray600, radius),
            child: box,
          )
        : box;
    if (onTap == null) return drawn;
    return Semantics(
      container: true,
      button: true,
      child: PressScale(scale: .98, onTap: onTap, child: drawn),
    );
  }
}

class _Dashes extends CustomPainter {
  const _Dashes(this.colour, this.radius);

  final Color colour;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(.5),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        canvas.drawPath(m.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.colour != colour;
}

/// The words over a part of a card. Small ones name a figure; from 12 up
/// they are the card's own title.
class Label extends StatelessWidget {
  const Label(
    this.text, {
    super.key,
    this.colour,
    this.size = 10,
    this.icon,
    this.align,
  });

  final String text;
  final Color? colour;
  final double size;
  final IconData? icon;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final title = size >= 12;
    final ink = colour ?? (title ? Tw.ink : Tw.gray500);
    final words = Text(
      text,
      textAlign: align,
      style: tx(
        title ? 15 : 12,
        ink,
        weight: title ? bold : FontWeight.w500,
        height: 1.3,
      ),
    );
    if (icon == null) return words;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: title ? 19 : 16, color: colour ?? Tw.indigo400),
        const SizedBox(width: 8),
        Flexible(child: words),
      ],
    );
  }
}

/// The heading over a group of cards, with something to tap beside it.
class SectionLabel extends StatelessWidget {
  const SectionLabel(
    this.text, {
    super.key,
    this.icon,
    this.action,
    this.onTap,
  });

  final String text;
  final IconData? icon;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (icon != null) ...[
        Icon(icon, size: 20, color: Tw.indigo400),
        const SizedBox(width: 8),
      ],
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            text,
            style: tx(18, Tw.ink, weight: bold, tracking: -.02, height: 1.3),
          ),
        ),
      ),
      if (action != null)
        Semantics(
          button: true,
          child: PressScale(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Text(
                action!,
                style: tx(14, Tw.indigo400, weight: semibold),
              ),
            ),
          ),
        ),
    ],
  );
}

/// A pill-shaped button. A coloured [fill] is the thing to do on the page;
/// a grey or outlined one is a side road.
class AppButton extends StatelessWidget {
  const AppButton(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.fill,
    this.colour,
    this.border,
    this.size = 12,
    this.weight = semibold,
    this.wide = false,
    this.busy = false,
    this.selected,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color? fill;
  final Color? colour;
  final Color? border;

  /// Up to 12 makes a small one for a row of them, more a full one.
  final double size;
  final FontWeight weight;
  final bool wide;
  final bool busy;

  /// Set when this is one of a set of choices.
  final bool? selected;

  static bool _solid(Color? c) =>
      c != null &&
      c.a > .9 &&
      c != Tw.gray600 &&
      c != Tw.gray700 &&
      c != Tw.gray800 &&
      c != Tw.gray850 &&
      c != Tw.gray900;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null && !busy;
    final dim = onTap == null && fill != null && !busy;
    final solid = _solid(fill) && !dim;
    final big = wide || size > 12;
    final ink = dim ? Tw.gray500 : colour ?? (solid ? Colors.white : Tw.ink);
    final face = dim
        ? Tw.gray850
        : fill == Tw.gray800
        ? Tw.gray850
        : fill ?? (border == null && !dim ? null : Colors.transparent);
    return Semantics(
      container: true,
      button: true,
      enabled: on,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: on ? onTap : null,
      child: PressScale(
        enabled: on,
        scale: .96,
        haptic: solid
            ? HapticFeedback.lightImpact
            : HapticFeedback.selectionClick,
        onTap: on ? onTap : null,
        child: AnimatedContainer(
          duration: Duration(milliseconds: stillness(context) ? 0 : 200),
          width: wide ? double.infinity : null,
          constraints: BoxConstraints(minHeight: big ? 50 : 38),
          padding: EdgeInsets.symmetric(
            horizontal: big ? 22 : 15,
            vertical: big ? 10 : 6,
          ),
          decoration: BoxDecoration(
            gradient: face == null
                ? null
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      solid ? Color.lerp(face, Colors.white, .12)! : face,
                      face,
                    ],
                  ),
            borderRadius: BorderRadius.circular(99),
            border: border == null || dim ? null : Border.all(color: border!),
            boxShadow: solid && big
                ? [
                    BoxShadow(
                      color: fill!.withValues(alpha: .28),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : const [],
          ),
          child: Row(
            mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy) ...[
                SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: ink),
                ),
                const SizedBox(width: 10),
              ] else if (icon != null) ...[
                Icon(icon, size: big ? 19 : 16, color: ink),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: tx(big ? 15 : 13, ink, weight: weight, height: 1.25),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A grey button for the less likely thing to do.
class QuietButton extends StatelessWidget {
  const QuietButton(this.label, {super.key, required this.onTap, this.icon});

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => AppButton(
    label,
    icon: icon,
    onTap: onTap,
    fill: Tw.gray850,
    colour: Tw.gray300,
  );
}

/// A small tinted pill with one or two words in it.
class Tag extends StatelessWidget {
  const Tag(
    this.text, {
    super.key,
    required this.colour,
    this.fill,
    this.icon,
    this.dot = false,
    this.size = 11.5,
  });

  final String text;
  final Color colour;
  final Color? fill;
  final IconData? icon;
  final bool dot;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: fill ?? colour.withValues(alpha: Look.isDark ? .14 : .1),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot) ...[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
        ],
        if (icon != null) ...[
          Icon(icon, size: size + 2.5, color: colour),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            text,
            style: tx(
              math.max(size, 11.5),
              colour,
              weight: semibold,
              height: 1.25,
            ),
          ),
        ),
      ],
    ),
  );
}

class RiskBadge extends StatelessWidget {
  const RiskBadge(this.risk, {super.key, this.checkedIn = true});

  final String? risk;
  final bool checkedIn;

  @override
  Widget build(BuildContext context) {
    if (!checkedIn) {
      return Tag('No check-in', colour: Tw.gray500, fill: Tw.gray850);
    }
    return switch (Tw.riskKey(risk)) {
      'green' => Tag('Low risk', colour: Tw.green400, dot: true),
      'yellow' => Tag('Caution', colour: Tw.yellow400, dot: true),
      'red' => Tag('High risk', colour: Tw.red400, dot: true),
      _ => Tag('Waiting', colour: Tw.gray500, fill: Tw.gray850),
    };
  }
}

/// A headline number in its own card.
class StatCard extends StatefulWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.colour,
    this.sub,
    this.info,
    this.icon,
    this.onTap,
  });

  final String label;
  final Object value;
  final Color? colour;
  final String? sub;
  final String? info;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(16),
    onTap:
        widget.onTap ??
        (widget.info == null ? null : () => setState(() => _open = !_open)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Label(widget.label, size: 14.5)),
            if (widget.icon != null || widget.info != null)
              Icon(
                widget.icon ?? Icons.info_outline_rounded,
                size: 17,
                color: widget.icon == null ? Tw.gray600 : widget.colour,
              ),
          ],
        ),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Figure(
            widget.value,
            style: score(46, widget.colour ?? Tw.ink),
          ),
        ),
        if (widget.sub != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(widget.sub!, style: tx(13.5, Tw.gray500, height: 1.35)),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topLeft,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    widget.info!,
                    style: tx(12, Tw.gray300, height: 1.5),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    ),
  );
}

/// Two columns of equal height.
class PairGrid extends StatelessWidget {
  const PairGrid({super.key, required this.children, this.gap = 12});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += 2) ...[
        if (i > 0) SizedBox(height: gap),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              if (i + 1 < children.length) ...[
                SizedBox(width: gap),
                Expanded(child: children[i + 1]),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}

/// A bar that grows once its card is on screen. [value] runs 0–1.
class GrowBar extends StatelessWidget {
  const GrowBar({
    super.key,
    required this.value,
    required this.colour,
    this.track,
    this.height = 7,
  });

  final double value;
  final Color colour;
  final Color? track;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: ColoredBox(
      color: track ?? Tw.gray700,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: OnSeen(
          builder: (context, t, _) => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: (value.clamp(0.0, 1.0) * t).toDouble(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [colour.withValues(alpha: .65), colour],
                ),
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A round gauge that sweeps up to its value, with whatever belongs in the
/// middle.
class Dial extends StatelessWidget {
  const Dial({
    super.key,
    required this.value,
    required this.colour,
    required this.child,
    this.size = 96,
    this.stroke,
    this.track,
    this.still = false,
  });

  /// 0–100, or null for no score yet.
  final num? value;
  final Color colour;
  final double size;
  final double? stroke;
  final Color? track;
  final Widget child;

  /// Drawn full at once, instead of sweeping up.
  final bool still;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: still
        ? _ring(1, Center(child: child))
        : OnSeen(
            duration: const Duration(milliseconds: 1500),
            child: Center(child: child),
            builder: (_, t, child) => _ring(t, child),
          ),
  );

  Widget _ring(double t, Widget? child) => CustomPaint(
    painter: DialPainter(
      (value ?? 0) / 100 * t,
      colour,
      track ?? Tw.gray700,
      stroke ?? size * .085,
    ),
    child: child,
  );
}

class DialPainter extends CustomPainter {
  const DialPainter(this.value, this.colour, this.track, this.stroke);

  final double value;
  final Color colour;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    final v = value.clamp(0.0, 1.0);
    if (v <= 0) return;
    // Turned so the seam of the gradient sits under the start of the arc.
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-math.pi / 2)
      ..translate(-size.width / 2, -size.height / 2);
    final sweep = math.pi * 2 * v;
    canvas.drawArc(
      rect,
      0,
      sweep,
      false,
      paint
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          colors: [Color.lerp(colour, track, .45)!, colour, colour],
          stops: [0, v * .9, 1],
          transform: const GradientRotation(-.12),
        ).createShader(rect),
    );
    // The leading end glows a little.
    final head =
        rect.center + Offset(math.cos(sweep), math.sin(sweep)) * rect.width / 2;
    canvas
      ..drawCircle(
        head,
        stroke * .95,
        Paint()..color = colour.withValues(alpha: .22),
      )
      ..drawCircle(head, stroke * .22, Paint()..color = Colors.white)
      ..restore();
  }

  @override
  bool shouldRepaint(DialPainter old) =>
      old.value != value || old.colour != colour || old.track != track;
}

/// A text box, with its name above it when it has one.
class AppInput extends StatelessWidget {
  const AppInput({
    super.key,
    required this.controller,
    required this.hint,
    this.label,
    this.icon,
    this.keyboard,
    this.lines = 1,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
    this.fill,
    this.focus = Tw.indigo500,
    this.obscure = false,
    this.autofocus = false,
    this.capitals = TextCapitalization.none,
    this.suffix,
    this.action,
    this.autofill,
    this.error,
  });

  final TextEditingController controller;
  final String hint;
  final String? label;
  final IconData? icon;
  final TextInputType? keyboard;
  final int lines;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Color? fill;
  final Color focus;
  final bool obscure;
  final bool autofocus;
  final TextCapitalization capitals;
  final Widget? suffix;
  final TextInputAction? action;
  final Iterable<String>? autofill;
  final String? error;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder edge(Color c, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: c, width: width),
    );
    final box = TextField(
      controller: controller,
      keyboardType: keyboard,
      minLines: lines,
      maxLines: lines,
      maxLength: maxLength,
      obscureText: obscure,
      autocorrect: !obscure && capitals != TextCapitalization.none,
      enableSuggestions: !obscure,
      autofocus: autofocus,
      autofillHints: autofill,
      textCapitalization: capitals,
      textInputAction: action,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: tx(16, Tw.ink, height: 1.4),
      cursorColor: focus,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: tx(15, Tw.gray500, height: 1.4),
        errorText: error,
        errorStyle: tx(12, Tw.red400, weight: FontWeight.w500),
        errorMaxLines: 2,
        counterText: '',
        isDense: true,
        filled: true,
        fillColor: fill ?? Tw.gray850,
        prefixIcon: icon == null
            ? null
            : Icon(icon, size: 20, color: Tw.gray500),
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: edge(Colors.transparent),
        enabledBorder: edge(Colors.transparent),
        focusedBorder: edge(focus, 1.5),
        errorBorder: edge(Tw.red500.withValues(alpha: .6)),
        focusedErrorBorder: edge(Tw.red500, 1.5),
      ),
    );
    return label == null ? box : Named(label!, child: box);
  }
}

/// A form field's name, over the field.
class Named extends StatelessWidget {
  const Named(
    this.label, {
    super.key,
    required this.child,
    this.optional = false,
  });

  final String label;
  final bool optional;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 7),
        child: Text.rich(
          TextSpan(
            text: label,
            children: [
              if (optional)
                TextSpan(
                  text: '  optional',
                  style: tx(12, Tw.gray500, weight: FontWeight.w400),
                ),
            ],
          ),
          style: tx(13, Tw.gray300, weight: semibold, height: 1.3),
        ),
      ),
      child,
    ],
  );
}

/// A panel that slides up from the bottom of the phone, with a grip to pull
/// it down again. It makes room for the keyboard.
Future<T?> showSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  Color? colour,
  EdgeInsets padding = const EdgeInsets.fromLTRB(20, 4, 20, 20),
  bool scrolls = true,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: colour ?? Tw.gray800,
  barrierColor: Colors.black.withValues(alpha: Look.isDark ? .66 : .42),
  elevation: 0,
  clipBehavior: Clip.antiAlias,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
  ),
  sheetAnimationStyle: AnimationStyle(
    duration: Duration(milliseconds: stillness(context) ? 0 : 420),
    reverseDuration: const Duration(milliseconds: 240),
    curve: const Cubic(.2, .9, .25, 1),
    reverseCurve: Curves.easeInCubic,
  ),
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Grip(),
          Flexible(
            child: scrolls
                ? SingleChildScrollView(
                    padding: padding,
                    child: Builder(builder: builder),
                  )
                : Padding(
                    padding: padding,
                    child: Builder(builder: builder),
                  ),
          ),
        ],
      ),
    ),
  ),
);

class _Grip extends StatelessWidget {
  const _Grip();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 40,
      height: 5,
      margin: const EdgeInsets.only(top: 10, bottom: 12),
      decoration: BoxDecoration(
        color: Tw.gray600,
        borderRadius: BorderRadius.circular(5),
      ),
    ),
  );
}

/// A sheet's title row, with its close button.
class SheetHeader extends StatelessWidget {
  const SheetHeader(this.title, {super.key, this.sub, this.poster = false});

  final String title;
  final String? sub;

  /// In the big sign-in lettering.
  final bool poster;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: poster
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title.toUpperCase(),
                          semanticsLabel: title,
                          textScaler: TextScaler.noScaling,
                          style: score(40, Tw.ink, tracking: .02),
                        ),
                      )
                    : Text(
                        title,
                        style: tx(
                          22,
                          Tw.ink,
                          weight: bold,
                          tracking: tight,
                          height: 1.25,
                        ),
                      ),
              ),
              if (sub != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(sub!, style: tx(14, Tw.gray400)),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        CloseX(onTap: () => Navigator.of(context).pop()),
      ],
    ),
  );
}

class CloseX extends StatelessWidget {
  const CloseX({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      RoundIcon(Icons.close_rounded, label: 'Close', onTap: onTap, size: 36);
}

/// A round button with an icon in it, for the top of a page.
class RoundIcon extends StatelessWidget {
  const RoundIcon(
    this.icon, {
    super.key,
    required this.label,
    required this.onTap,
    this.size = 42,
    this.badge = 0,
    this.colour,
    this.fill,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final int badge;
  final Color? colour;
  final Color? fill;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: badge > 0 ? '$label, $badge new' : label,
    excludeSemantics: true,
    onTap: onTap,
    child: PressScale(
      scale: .9,
      onTap: onTap,
      child: SizedBox.square(
        // Small ones still take a whole finger.
        dimension: math.max(size, 44),
        child: Center(
          child: Badge(
            isLabelVisible: badge > 0,
            backgroundColor: Tw.rose500,
            textColor: Colors.white,
            label: Text(badge > 9 ? '9+' : '$badge'),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: fill ?? Tw.gray850,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: size * .5, color: colour ?? Tw.gray300),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The two letters that stand for a name.
String initialsOf(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((p) => p.isNotEmpty)
    .take(2)
    .map((p) => p[0].toUpperCase())
    .join();

/// Somebody's photo, or their initials on a tint.
class Avatar extends StatelessWidget {
  const Avatar(
    this.name, {
    super.key,
    this.photo,
    this.size = 44,
    this.colour = Tw.indigo500,
  });

  final String name;
  final Uint8List? photo;
  final double size;
  final Color colour;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(colour, Colors.white, .22)!, colour],
        ),
      ),
      child: photo != null
          ? Image.memory(
              photo!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => _letters(),
            )
          : _letters(),
    ),
  );

  Widget _letters() => Text(
    initialsOf(name).isEmpty ? '?' : initialsOf(name),
    textScaler: TextScaler.noScaling,
    style: tx(size * .36, Colors.white, weight: bold, height: 1),
  );
}

/// Rows in one rounded block with hairlines between them, as phones do it.
class Group extends StatelessWidget {
  const Group({super.key, this.title, this.footer, required this.children});

  final String? title;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 9),
          child: Text(title!, style: tx(13, Tw.gray500, weight: semibold)),
        ),
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (i, row) in children.indexed) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 58),
                  child: Divider(height: 1, color: Tw.gray700),
                ),
              row,
            ],
          ],
        ),
      ),
      if (footer != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(footer!, style: tx(12, Tw.gray500, height: 1.45)),
        ),
    ],
  );
}

/// One row of a [Group].
class RowTile extends StatelessWidget {
  const RowTile(
    this.title, {
    super.key,
    this.icon,
    this.tint,
    this.sub,
    this.value,
    this.trailing,
    this.onTap,
    this.danger = false,
  });

  final String title;
  final IconData? icon;
  final Color? tint;
  final String? sub;

  /// Shown at the end of the row, in grey.
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final colour = danger ? Tw.red400 : tint ?? Tw.indigo400;
    final row = Container(
      color: Colors.transparent,
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: colour.withValues(alpha: .13),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: colour),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            // A short value leaves its half of the row to the title.
            flex: (value?.length ?? 0) > 12 ? 1 : 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: tx(
                    15,
                    danger ? Tw.red400 : Tw.ink,
                    weight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
                if (sub != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(sub!, style: tx(12.5, Tw.gray500, height: 1.4)),
                  ),
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                value!,
                textAlign: TextAlign.right,
                style: tx(14, Tw.gray400, height: 1.35),
              ),
            ),
          ],
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          if (onTap != null && trailing == null) ...[
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, size: 20, color: Tw.gray600),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      container: true,
      button: true,
      child: PressScale(scale: .985, onTap: onTap, child: row),
    );
  }
}

/// Nothing here yet, and what to do about it.
class Empty extends StatelessWidget {
  const Empty({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.action,
    this.onTap,
    this.colour = Tw.indigo500,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onTap;
  final Color colour;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
    child: Column(
      children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: colour.withValues(alpha: .12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 34, color: colour),
        ),
        const SizedBox(height: 18),
        Text(
          title,
          textAlign: TextAlign.center,
          style: tx(20, Tw.ink, weight: bold, tracking: tight, height: 1.3),
        ),
        const SizedBox(height: 6),
        Text(
          text,
          textAlign: TextAlign.center,
          style: tx(14.5, Tw.gray400, height: 1.5),
        ),
        if (action != null) ...[
          const SizedBox(height: 22),
          AppButton(action!, onTap: onTap, fill: Tw.indigo600, size: 15),
        ],
      ],
    ),
  );
}

/// A block of the page's own grey with a light passing over it.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, this.height = 16, this.width, this.radius = 14});

  final double height;
  final double? width;
  final double radius;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    stillness(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => Container(
      width: widget.width ?? double.infinity,
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        gradient: LinearGradient(
          begin: Alignment(-3 + 4 * _c.value, 0),
          end: Alignment(-1 + 4 * _c.value, 0),
          colors: [Tw.gray850, Tw.gray700, Tw.gray850],
        ),
      ),
    ),
  );
}

/// What a page shows while its first data loads: the shape of what is coming.
class PageSkeleton extends StatelessWidget {
  const PageSkeleton({super.key, this.cards = 3});

  final int cards;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: Column(
      children: [
        const Shimmer(height: 220, radius: 28),
        const SizedBox(height: 16),
        const PairGrid(
          children: [
            Shimmer(height: 96, radius: 22),
            Shimmer(height: 96, radius: 22),
          ],
        ),
        for (var i = 0; i < cards; i++)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Shimmer(height: 84, radius: 22),
          ),
      ],
    ),
  );
}

/// The AthleteIQ mark and name, in the website's poster type. [size] is the
/// height of the mark.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 52, this.ink, this.stacked = false});

  final double size;

  /// The name's colour, for a stage that is dark in both looks.
  final Color? ink;

  /// The name under the mark instead of beside it.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final type = stacked ? size * .74 : size * .9;
    final name = Text.rich(
      TextSpan(
        text: 'ATHLETE',
        children: [
          TextSpan(
            text: 'IQ',
            style: TextStyle(
              color: ink == null ? Tw.indigo400 : const Color(0xFF818CF8),
            ),
          ),
        ],
      ),
      textScaler: TextScaler.noScaling,
      style: score(type, ink ?? Tw.ink, tracking: .035),
    );
    return Semantics(
      label: 'AthleteIQ',
      image: true,
      excludeSemantics: true,
      child: Flex(
        direction: stacked ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Tw.indigo500.withValues(alpha: .45),
                  blurRadius: size * .5,
                  offset: Offset(0, size * .1),
                ),
              ],
            ),
            child: LogoMark(size: size),
          ),
          SizedBox.square(dimension: size * (stacked ? .22 : .24)),
          // Capitals in this type sit a little high in their line.
          Padding(
            padding: EdgeInsets.only(top: type * .06),
            child: name,
          ),
        ],
      ),
    );
  }
}

/// Only the round mark, whose line draws itself like a heartbeat.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: stillness(context) ? 1 : 0, end: 1),
    duration: const Duration(milliseconds: 1400),
    curve: Curves.easeInOutCubic,
    builder: (_, t, _) =>
        CustomPaint(size: Size.square(size), painter: _LogoPainter(t)),
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.drawn);

  final double drawn;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 176)
      ..translate(-24, -30);
    canvas.drawCircle(
      const Offset(112, 118),
      88,
      Paint()..color = Tw.indigo600,
    );
    final line = Path()
      ..addPolygon(const [
        Offset(32, 118),
        Offset(60, 118),
        Offset(80, 52),
        Offset(100, 168),
        Offset(122, 72),
        Offset(144, 118),
        Offset(192, 118),
      ], false);
    final m = line.computeMetrics().first;
    canvas.drawPath(
      m.extractPath(0, m.length * drawn),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = Tw.emerald500;
    if (drawn > .35) {
      canvas.drawCircle(const Offset(80, 52), 10, dot);
    }
    if (drawn > .75) {
      canvas.drawCircle(const Offset(122, 72), 10, dot);
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.drawn != drawn;
}
