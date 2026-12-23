import 'package:material_ui/material_ui.dart';

import '../../features/pacer/presentation/pacer_button.dart';
import '../widgets/motion.dart' show stillness;
import 'kit.dart' show Gap, RoundIcon;
import 'lap_refresh.dart';
import 'reveal.dart';
import 'tab_shell.dart';
import 'tw.dart';

/// A page. Its large title shrinks into the bar at the top as the page is
/// scrolled, sections rise as they are reached, a pull runs a lap of the
/// track while it refreshes, and Pacer waits in the corner.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.children,
    this.title,
    this.sub,
    this.actions = const [],
    this.leading,
    this.onRefresh,
    this.padding = 16,
    this.pacer = true,
    this.about = '',
    this.bottom,
    this.lazy = false,
    this.controller,
    this.badge,
    this.badgeAfter = 200,
  });

  /// Each child is one section and moves on its own. Put the gap under a
  /// section inside it (see [Gap]) so a hidden section takes its gap along.
  final List<Widget> children;
  final String? title;
  final String? sub;

  /// Round buttons at the end of the bar.
  final List<Widget> actions;

  /// Before the title on a first page, where there is no way back.
  final Widget? leading;
  final Future<void> Function()? onRefresh;
  final double padding;
  final bool pacer;

  /// The athlete this page is about, so Pacer knows who "they" are.
  final String about;

  /// Pinned under the page, such as the button that sends a form.
  final Widget? bottom;

  /// Builds sections as they are scrolled to, for a page as long as a squad.
  final bool lazy;
  final ScrollController? controller;

  /// Shown in the bar once the page has moved [badgeAfter], when the large
  /// version of it is out of sight. A tap goes back up to it.
  final Widget? badge;
  final double badgeAfter;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    final inTab = TabShell.holds(context);
    final back =
        leading == null && (ModalRoute.of(context)?.canPop ?? false) && !inTab;
    final room = EdgeInsets.fromLTRB(
      padding,
      title == null ? padding + inset.top : 12,
      padding,
      padding + (bottom == null ? inset.bottom : 0) + (pacer ? 72 : 8),
    );
    // Keeps a section's place in the list. A GlobalKey belongs to one widget
    // only, so that one is not used twice.
    Widget section(Widget child) => child is Gap || child is Settled
        ? child
        : Reveal(key: child.key is GlobalKey ? null : child.key, child: child);

    Widget list = CustomScrollView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (title != null)
          SliverPersistentHeader(
            pinned: true,
            delegate: _TitleBar(
              title: title!,
              sub: sub,
              top: inset.top,
              back: back,
              leading: leading,
              actions: [
                if (badge != null) _Badge(after: badgeAfter, child: badge!),
                ...actions,
              ],
            ),
          ),
        SliverPadding(
          padding: room,
          sliver: lazy
              ? SliverList.builder(
                  itemCount: children.length,
                  itemBuilder: (_, i) => section(children[i]),
                )
              : SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final child in children) section(child)],
                  ),
                ),
        ),
      ],
    );
    if (onRefresh != null) {
      list = LapRefresh(onRefresh: onRefresh!, child: list);
    }
    return Scaffold(
      backgroundColor: Tw.gray900,
      bottomNavigationBar: bottom,
      body: Stack(
        children: [
          Positioned.fill(child: RevealHost(child: list)),
          if (title == null)
            // The clock and battery stay readable over a scrolled page.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: inset.top,
              child: ColoredBox(color: Tw.gray900),
            ),
          if (pacer && !inTab) PacerButton(about: about),
        ],
      ),
    );
  }
}

/// Pops into the bar when the page is far enough down.
class _Badge extends StatelessWidget {
  const _Badge({required this.after, required this.child});

  final double after;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final at = Scrollable.of(context).position;
    final time = Duration(milliseconds: stillness(context) ? 0 : 260);
    return ListenableBuilder(
      listenable: at,
      builder: (context, _) {
        final on = at.hasPixels && at.pixels > after;
        return IgnorePointer(
          ignoring: !on,
          child: ExcludeSemantics(
            excluding: !on,
            child: Semantics(
              button: true,
              hint: 'Back to the top',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => stillness(context)
                    ? at.jumpTo(0)
                    : at.animateTo(
                        0,
                        duration: const Duration(milliseconds: 520),
                        curve: Curves.easeOutCubic,
                      ),
                child: SizedBox.square(
                  dimension: 44,
                  child: AnimatedOpacity(
                    opacity: on ? 1 : 0,
                    duration: time,
                    child: AnimatedScale(
                      scale: on ? 1 : .5,
                      duration: time,
                      curve: Curves.easeOutBack,
                      child: Center(child: child),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A section that is there from the first frame, for something that flies in
/// from the page before.
class Settled extends StatelessWidget {
  const Settled({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// The large title and the bar it folds into.
class _TitleBar extends SliverPersistentHeaderDelegate {
  _TitleBar({
    required this.title,
    required this.sub,
    required this.top,
    required this.back,
    required this.leading,
    required this.actions,
  });

  final String title;
  final String? sub;
  final double top;
  final bool back;
  final Widget? leading;
  final List<Widget> actions;

  static const _bar = 56.0, _large = 32.0, _small = 18.0;

  bool get _taken => back || leading != null;

  @override
  double get minExtent => top + _bar;

  /// With something at the start of the bar the title has a row of its own.
  @override
  double get maxExtent =>
      minExtent + (_taken ? 44 : 0) + (sub == null ? 0 : 22) + 4;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final span = maxExtent - minExtent;
    final t = span <= 0 ? 1.0 : (shrink / span).clamp(0.0, 1.0);
    final e = Curves.easeInOut.transform(t);
    double mix(double a, double b) => a + (b - a) * e;
    final width = MediaQuery.sizeOf(context).width;
    final room = actions.length * 48.0 + 12;
    final scale = mix(1, _small / _large);
    final left = mix(18, _taken ? 64 : 18);
    final right = mix(_taken ? 18 : room, room);
    const line = _large * 1.25;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Tw.gray900,
              border: Border(
                bottom: BorderSide(color: Tw.gray700.withValues(alpha: t)),
              ),
            ),
          ),
        ),
        if (_taken)
          Positioned(
            left: 12,
            top: top + (_bar - 44) / 2,
            child:
                leading ??
                RoundIcon(
                  Icons.arrow_back_rounded,
                  label: 'Back',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
          ),
        Positioned(
          right: 12,
          top: top + (_bar - 44) / 2,
          child: Row(mainAxisSize: MainAxisSize.min, children: actions),
        ),
        Positioned(
          left: left,
          top: top + mix(_taken ? _bar : 10, (_bar - line * scale) / 2),
          width: (width - left - right) / scale,
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.topLeft,
            child: Semantics(
              header: true,
              child: _Rise(
                key: ValueKey(title),
                // A long name gets smaller rather than losing its end.
                child: SizedBox(
                  height: line,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      title,
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: tx(
                        _large,
                        Tw.ink,
                        weight: bold,
                        tracking: -.03,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (sub != null)
          Positioned(
            left: 18,
            right: 18,
            top: top + (_taken ? _bar : 10) + line + 1 - shrink * .6,
            child: IgnorePointer(
              child: Opacity(
                opacity: (1 - t * 2.4).clamp(0, 1),
                child: Text(
                  sub!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: tx(14, Tw.gray500, height: 1.35),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  bool shouldRebuild(_TitleBar old) => true;
}

/// Lifts a title out from behind its own line, once.
class _Rise extends StatelessWidget {
  const _Rise({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: stillness(context) ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 760),
      curve: const Interval(.18, 1, curve: Cubic(.2, .8, .2, 1)),
      child: child,
      builder: (_, t, child) => FractionalTranslation(
        translation: Offset(0, 1.05 * (1 - t)),
        child: child,
      ),
    ),
  );
}
