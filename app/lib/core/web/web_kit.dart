import 'package:material_ui/material_ui.dart';

import '../../features/pacer/presentation/pacer_button.dart';
import '../widgets/motion.dart' show PressScale, stillness;
import 'tw.dart';
import 'web_motion.dart';

export 'tw.dart';
export 'web_motion.dart';

/// The pieces the website's portal pages are built from, at the size a phone
/// sees them.

/// A page: gray-900, sixteen pixels of margin, sections that rise as they
/// are reached, and Pacer in the corner.
class WebPage extends StatelessWidget {
  const WebPage({
    super.key,
    required this.children,
    this.onRefresh,
    this.padding = 16,
    this.pacer = true,
    this.about = '',
    this.bottom,
    this.lazy = false,
  });

  /// Each child is one section and moves on its own. Put the gap under a
  /// section inside it (see [Gap]) so a hidden section takes its gap along.
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final double padding;
  final bool pacer;

  /// The athlete this page is about, so Pacer knows who "they" are.
  final String about;

  /// Pinned under the page, such as a message box.
  final Widget? bottom;

  /// Builds sections as they are scrolled to, for a page as long as a squad.
  final bool lazy;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context);
    final room = EdgeInsets.fromLTRB(
      padding,
      padding + inset.top,
      padding,
      padding + inset.bottom + (pacer ? 76 : 0),
    );
    Widget section(Widget child) =>
        child is Gap ? child : Reveal(key: child.key, child: child);
    Widget list = lazy
        ? ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: room,
            itemCount: children.length,
            itemBuilder: (_, i) => section(children[i]),
          )
        : SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: room,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final child in children) section(child)],
            ),
          );
    if (onRefresh != null) {
      list = RefreshIndicator(
        onRefresh: onRefresh!,
        color: Tw.indigo400,
        backgroundColor: Tw.gray800,
        edgeOffset: inset.top,
        child: list,
      );
    }
    return Scaffold(
      backgroundColor: Tw.gray900,
      bottomNavigationBar: bottom,
      body: Stack(
        children: [
          Positioned.fill(child: RevealHost(child: list)),
          // The clock and battery stay readable over a scrolled page.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: inset.top,
            child: const ColoredBox(color: Tw.gray900),
          ),
          if (pacer) PacerButton(about: about),
        ],
      ),
    );
  }
}

class Gap extends StatelessWidget {
  const Gap(this.size, {super.key});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(height: size, width: size);
}

/// `bg-gray-800 rounded-2xl border border-gray-700`.
class WebCard extends StatelessWidget {
  const WebCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.colour = Tw.gray800,
    this.border = Tw.gray700,
    this.radius = 16,
    this.onTap,
    this.dashed = false,
  });

  /// The darker box that sits inside a card.
  const WebCard.inset({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.colour = const Color(0x80111827),
    this.border = const Color(0x80374151),
    this.radius = 12,
    this.onTap,
    this.dashed = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color colour;
  final Color border;
  final double radius;
  final VoidCallback? onTap;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: colour,
        borderRadius: BorderRadius.circular(radius),
        border: dashed ? null : Border.all(color: border),
      ),
      child: child,
    );
    final drawn = dashed
        ? CustomPaint(foregroundPainter: _Dashes(border, radius), child: box)
        : box;
    if (onTap == null) return drawn;
    return Semantics(
      container: true,
      button: true,
      child: PressScale(
        scale: .985,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: drawn,
        ),
      ),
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
      for (var d = 0.0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, d + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.colour != colour;
}

/// The small wide-spaced capitals over almost everything on the site.
class Label extends StatelessWidget {
  const Label(
    this.text, {
    super.key,
    this.colour = Tw.gray500,
    this.size = 10,
    this.weight = black,
    this.tracking = widest,
    this.align,
  });

  final String text;
  final Color colour;
  final double size;
  final FontWeight weight;
  final double tracking;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    textAlign: align,
    semanticsLabel: text,
    style: tx(size, colour, weight: weight, tracking: tracking),
  );
}

/// Every button on the site: a filled or outlined rounded rectangle.
class WebButton extends StatelessWidget {
  const WebButton(
    this.label, {
    super.key,
    required this.onTap,
    this.fill,
    this.colour = Colors.white,
    this.border,
    this.size = 12,
    this.weight = bold,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    this.radius = 12,
    this.wide = false,
    this.busy = false,
    this.offFill = Tw.gray700,
    this.offColour = Tw.gray500,
    this.tracking = 0,
  });

  final String label;
  final VoidCallback? onTap;
  final Color? fill;
  final Color colour;
  final Color? border;
  final double size;
  final FontWeight weight;
  final EdgeInsets padding;
  final double radius;
  final bool wide;
  final bool busy;
  final Color offFill;
  final Color offColour;
  final double tracking;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null && !busy;
    final dim = !on && fill != null && !busy;
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: tx(
        size,
        dim ? offColour : colour,
        weight: weight,
        tracking: tracking,
      ),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      onTap: on ? onTap : null,
      child: PressScale(
        enabled: on,
        scale: .96,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: on ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: wide ? double.infinity : null,
            padding: padding,
            decoration: BoxDecoration(
              color: dim ? offFill : fill,
              borderRadius: BorderRadius.circular(radius),
              border: border == null ? null : Border.all(color: border!),
            ),
            child: Row(
              mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy) ...[
                  SizedBox.square(
                    dimension: size + 2,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colour,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(child: text),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `← Dashboard` and the other quiet outlined buttons in a page header.
class QuietButton extends StatelessWidget {
  const QuietButton(
    this.label, {
    super.key,
    required this.onTap,
    this.size = 14,
  });

  final String label;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) => WebButton(
    label,
    onTap: onTap,
    border: Tw.gray600,
    colour: Tw.gray400,
    size: size,
    weight: FontWeight.w400,
  );
}

/// A small coloured tag. `colour` is the text; the fill and border are the
/// same colour at the site's 10% and 20%.
class Tag extends StatelessWidget {
  const Tag(
    this.text, {
    super.key,
    required this.colour,
    this.fill,
    this.border,
    this.radius = 99,
    this.size = 10,
    this.weight = bold,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    this.tracking = widest,
    this.upper = true,
  });

  final String text;
  final Color colour;
  final Color? fill;
  final Color? border;
  final double radius;
  final double size;
  final FontWeight weight;
  final EdgeInsets padding;
  final double tracking;
  final bool upper;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: fill ?? colour.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border ?? colour.withValues(alpha: .22)),
    ),
    child: Text(
      upper ? text.toUpperCase() : text,
      semanticsLabel: text,
      style: tx(size, colour, weight: weight, tracking: tracking),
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
      return const Tag(
        'No check-in',
        colour: Tw.gray500,
        fill: Tw.gray800,
        border: Tw.gray700,
      );
    }
    return switch (Tw.riskKey(risk)) {
      'green' => const Tag('✅ Low Risk', colour: Tw.green400),
      'yellow' => const Tag('⚠️ Caution', colour: Tw.yellow400),
      'red' => const Tag('🚨 High Risk', colour: Tw.red400),
      _ => const Tag(
        '—',
        colour: Tw.gray500,
        fill: Tw.gray800,
        border: Tw.gray700,
      ),
    };
  }
}

/// A headline number in its own card.
class StatCard extends StatefulWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.colour,
    this.sub,
    this.subtitle,
    this.info,
  });

  final String label;
  final Object value;
  final Color colour;
  final String? sub;
  final String? subtitle;
  final String? info;

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => WebCard(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.info == null
              ? null
              : () => setState(() => _open = !_open),
          child: Row(
            children: [
              Flexible(child: Label(widget.label)),
              if (widget.info != null) ...[
                const SizedBox(width: 6),
                Semantics(
                  container: true,
                  button: true,
                  label: 'What is ${widget.label}?',
                  excludeSemantics: true,
                  child: Container(
                    width: 16,
                    height: 16,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Tw.gray700,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      'i',
                      style: tx(9, Tw.gray400, weight: bold, height: 1),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Figure(
            widget.value,
            style: tx(36, widget.colour, weight: black, tracking: tight),
          ),
        ),
        if (widget.sub != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Label(widget.sub!, weight: bold),
          ),
        if (widget.subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              widget.subtitle!.toUpperCase(),
              style: tx(10, Tw.rose400, weight: bold, italic: true),
            ),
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
                    style: tx(12, Tw.gray300, height: relaxed),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    ),
  );
}

/// Two columns of equal height, as the site's grids are.
class PairGrid extends StatelessWidget {
  const PairGrid({super.key, required this.children, this.gap = 16});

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
              SizedBox(width: gap),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink(),
              ),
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
    this.track = const Color(0x80374151),
    this.height = 6,
  });

  final double value;
  final Color colour;
  final Color track;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: ColoredBox(
      color: track,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: OnSeen(
          builder: (context, t, _) => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: (value.clamp(0.0, 1.0) * t).toDouble(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colour,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The readiness ring, with whatever belongs in the middle.
class WebRing extends StatelessWidget {
  const WebRing({
    super.key,
    required this.value,
    required this.colour,
    required this.child,
    this.size = 96,
  });

  /// 0–100, or null for no score yet.
  final num? value;
  final Color colour;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: OnSeen(
      duration: const Duration(milliseconds: 1500),
      child: Center(child: child),
      builder: (context, t, child) => CustomPaint(
        painter: _RingPainter((value ?? 0) / 100 * t, colour),
        child: child,
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, this.colour);

  final double value;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 80;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: 34 * unit,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * unit
      ..color = Tw.gray700;
    canvas.drawArc(rect, 0, 6.2832, false, paint);
    if (value <= 0) return;
    canvas.drawArc(
      rect,
      -1.5708,
      6.2832 * value,
      false,
      paint
        ..color = colour
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.colour != colour;
}

/// A text box in the site's style.
class WebInput extends StatelessWidget {
  const WebInput({
    super.key,
    required this.controller,
    required this.hint,
    this.keyboard,
    this.lines = 1,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
    this.fill = Tw.gray900,
    this.focus = Tw.indigo500,
    this.obscure = false,
    this.autofocus = false,
    this.capitals = TextCapitalization.none,
    this.suffix,
  });

  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboard;
  final int lines;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Color fill;
  final Color focus;
  final bool obscure;
  final bool autofocus;
  final TextCapitalization capitals;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder edge(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c),
    );
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      minLines: lines,
      maxLines: lines,
      maxLength: maxLength,
      obscureText: obscure,
      autofocus: autofocus,
      textCapitalization: capitals,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: tx(16, Colors.white, height: 1.4),
      cursorColor: focus,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: tx(14, Tw.gray500, height: 1.4),
        counterText: '',
        isDense: true,
        filled: true,
        fillColor: fill,
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: edge(Tw.gray700),
        enabledBorder: edge(Tw.gray700),
        focusedBorder: edge(focus),
      ),
    );
  }
}

/// A pop-up over the page, as the site's modals are: a dimmed page and a
/// panel that settles into the middle of it.
Future<T?> showWebModal<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  Color colour = Tw.gray800,
  EdgeInsets padding = const EdgeInsets.all(24),
  bool scrolls = true,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Close',
  barrierColor: Colors.black.withValues(alpha: .75),
  transitionDuration: Duration(milliseconds: stillness(context) ? 0 : 280),
  transitionBuilder: (context, t, _, child) {
    final v = CurvedAnimation(parent: t, curve: const Cubic(.2, .8, .2, 1));
    return FadeTransition(
      opacity: v,
      child: AnimatedBuilder(
        animation: v,
        child: child,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, 14 * (1 - v.value)),
          child: Transform.scale(scale: .97 + .03 * v.value, child: child),
        ),
      ),
    );
  },
  pageBuilder: (context, _, _) => SafeArea(
    child: Padding(
      padding: MediaQuery.viewInsetsOf(context) + const EdgeInsets.all(16),
      child: Center(
        child: Material(
          color: colour,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Tw.gray700),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 512),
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
        ),
      ),
    ),
  ),
);

/// The title row of a modal, with its ✕.
class ModalHeader extends StatelessWidget {
  const ModalHeader(this.title, {super.key, this.sub, this.size = 24});

  final String title;
  final String? sub;
  final double size;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: tx(size, Colors.white, weight: black, tracking: tight),
              ),
              if (sub != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(sub!, style: tx(12, Tw.gray500)),
                ),
            ],
          ),
        ),
        CloseX(onTap: () => Navigator.of(context).pop()),
      ],
    ),
  );
}

class CloseX extends StatelessWidget {
  const CloseX({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: 'Close',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Center(child: Text('✕', style: tx(20, Tw.gray400, height: 1))),
      ),
    ),
  );
}

/// The site's shimmering placeholder.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, this.height = 16, this.width, this.radius = 12});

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
          colors: const [Tw.gray800, Tw.gray700, Tw.gray800],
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
        const PairGrid(
          gap: 12,
          children: [
            Shimmer(height: 96),
            Shimmer(height: 96),
            Shimmer(height: 96),
            Shimmer(height: 96),
          ],
        ),
        for (var i = 0; i < cards; i++)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: WebCard(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Shimmer(width: 48, height: 48),
                      SizedBox(width: 12),
                      Expanded(child: Shimmer(height: 16)),
                      SizedBox(width: 40),
                    ],
                  ),
                  SizedBox(height: 16),
                  Shimmer(height: 64),
                  SizedBox(height: 12),
                  Shimmer(height: 40),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// The logo from the website's header.
class WebLogo extends StatelessWidget {
  const WebLogo({super.key, this.height = 32, this.onTap});

  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final unit = height / 240;
    TextStyle s(double size, Color c, FontWeight w, double spacing) => tx(
      size * unit,
      c,
      weight: w,
      height: 1,
    ).copyWith(letterSpacing: spacing * unit);
    return Semantics(
      label: 'AthleteIQ',
      image: true,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          height: height,
          width: 680 * unit,
          child: CustomPaint(
            painter: const _LogoPainter(),
            child: Padding(
              padding: EdgeInsets.only(left: 226 * unit),
              child: Align(
                alignment: const Alignment(-1, -.06),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      text: 'Athlete',
                      style: s(62, Colors.white, bold, -1),
                      children: [
                        TextSpan(
                          text: 'IQ',
                          style: s(62, Tw.indigo500, bold, -1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / 240);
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
    canvas.drawPath(
      line,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = Tw.emerald500;
    canvas
      ..drawCircle(const Offset(80, 52), 6, dot)
      ..drawCircle(const Offset(122, 72), 6, dot);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => false;
}

/// `text-sm font-bold text-gray-300 uppercase tracking-widest`.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.weight = bold});

  final String text;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) =>
      Label(text, size: 14, colour: Tw.gray300, weight: weight);
}
