import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'icon_tile.dart';
import 'motion.dart';

/// Shared building blocks for the app's look: cards drawn as a faint gradient
/// over the page, pills, section labels, stat tiles and the sticky action bar.

/// A card. On a near-black page a flat fill reads as a hole, so a card is a
/// gradient — a touch of light at the top-left, almost nothing at the
/// bottom-right — with a hairline border and a wide, soft shadow.
class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
    this.color,
    this.borderColor,
    this.gradient,
    this.shadow = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// A flat fill instead of the default gradient.
  final Color? color;
  final Color? borderColor;
  final Gradient? gradient;
  final bool shadow;

  @override
  Widget build(BuildContext context) => PressScale(
    enabled: onTap != null,
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow
            ? const [
                BoxShadow(
                  color: Brand.shadowSoft,
                  blurRadius: 26,
                  offset: Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: Material(
        color: color ?? Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            // Flat card colour unless a caller asks for a gradient.
            // The glass wash belongs to the landing page; on a page of
            // eight stacked cards it read as a rendering fault.
            color: color == null && gradient == null ? AppColors.card : null,
            gradient: color == null ? gradient : null,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: borderColor ?? AppColors.outline),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    ),
  );
}

/// Small rounded label: tinted background, coloured text, optional dot.
class SoftPill extends StatelessWidget {
  const SoftPill({
    super.key,
    required this.label,
    this.color,
    this.background,
    this.icon,
    this.dot = false,
  });

  final String label;
  final Color? color;
  final Color? background;
  final IconData? icon;
  final bool dot;

  Color get _color => color ?? AppColors.primaryDark;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      // Tint only, no border: a hairline around a 10% fill was the thing
      // making every small label look like a badge.
      color: background ?? _color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot) ...[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
        ],
        if (icon != null) ...[
          Icon(icon, size: 13, color: _color),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            // Sentence case. Ten-point capitals read as shouting, and
            // there are a dozen of them on a squad list.
            label,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(12.5, weight: FontWeight.w600, color: _color),
          ),
        ),
      ],
    ),
  );
}

/// A [SoftPill] that knows the app's statuses.
///
/// Colour alone is not a status. A coach reading this list in sunlight, or
/// one of the eight percent of men who cannot separate the green from the
/// amber, gets the same answer as everyone else because the word and the
/// icon are always there too.
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key, this.compact = false});

  /// Case-insensitive: 'ready', 'MANAGE', 'Hold back', 'live', 'present',
  /// 'out'. Anything unrecognised reads as unknown rather than as bad.
  final String status;

  /// Drops the icon, for a tight row where the word is enough.
  final bool compact;

  /// The colour alone, for callers that need to tint something to match a
  /// pill without drawing one.
  static Color statusColour(String s) => _look(s).$1;

  static (Color, IconData) _look(String s) => switch (s.toLowerCase().trim()) {
    'ready' => (AppColors.success, Icons.check_circle_rounded),
    'present' => (AppColors.success, Icons.check_rounded),
    'live' => (AppColors.success, Icons.sensors_rounded),
    'online' => (AppColors.success, Icons.cloud_done_rounded),
    'manage' => (AppColors.warning, Icons.tune_rounded),
    'out' => (AppColors.warning, Icons.remove_circle_outline_rounded),
    'hold' || 'hold back' => (AppColors.danger, Icons.pan_tool_rounded),
    _ => (AppColors.inkFaint, Icons.remove_rounded),
  };

  @override
  Widget build(BuildContext context) {
    final (colour, _) = _look(status);
    // A dot rather than a glyph, always. The icon set (a raised palm for
    // "hold back", a tuning slider for "manage") was decoration standing
    // in for a word that is right there next to it.
    return SoftPill(label: _sentence(status), color: colour, dot: true);
  }

  /// 'HOLD BACK' and 'hold back' both come out as 'Hold back': callers
  /// pass whatever the API gave them.
  static String _sentence(String s) {
    final t = s.trim();
    if (t.isEmpty) return t;
    return t[0].toUpperCase() + t.substring(1).toLowerCase();
  }
}

/// A bottom sheet with the app's chrome on it: a grab handle, an optional
/// title, and padding that clears the gesture bar.
///
/// [useRootNavigator] is not optional. The tab bar is painted by the shell,
/// so a sheet pushed on a branch navigator renders *underneath* it, which
/// hid the confirm button on the add-athlete form.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required Widget child,
  String? title,
  bool scrollable = true,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: scrollable,
  backgroundColor: AppColors.card,
  barrierColor: Colors.black.withValues(alpha: 0.6),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
  ),
  builder: (context) => AppBottomSheet(title: title, child: child),
);

class AppBottomSheet extends StatelessWidget {
  const AppBottomSheet({super.key, required this.child, this.title});

  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      // Lifts the sheet clear of the keyboard when it holds a text field.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.stroke,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                // Sentence case at reading size, like the rest of the app.
                child: Text(
                  title!,
                  style: AppType.body(
                    20,
                    weight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
          // The sheet owns the side margins. Before, only the title was
          // padded, so any child that did not add its own ran edge to edge
          // and its rounded ends were clipped by the screen.
          // Scrolls when it runs out of room (a small phone with the
          // keyboard up) instead of overflowing, so a sheet can never
          // clip its own button.
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: child,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The title block at the top of a page, which shrinks into a bar as the page
/// scrolls.
///
/// The big type earns its height — it is how you know at a glance which of
/// five near-identical dark screens you are on — but only while there is
/// nothing else to read. Once the list is moving, the title gives the height
/// back and a hairline takes over the job of separating it from whatever is
/// sliding underneath.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.actions = const [],
    this.size,
    this.back = false,
    this.onBack,
    this.collapses = true,
  });

  final String title;
  final String? eyebrow;
  final List<Widget> actions;
  final double? size;
  final bool back;
  final VoidCallback? onBack;

  /// Off for the few pages that are not a scrolling list, where there is
  /// nothing for the title to get out of the way of.
  final bool collapses;

  @override
  Widget build(BuildContext context) {
    final depth = collapses ? ScrollDepth.maybeOf(context) : null;
    if (depth == null) return _bar(context, 0);
    return ValueListenableBuilder<double>(
      valueListenable: depth,
      builder: (context, value, _) =>
          _bar(context, (value / 54).clamp(0.0, 1.0)),
    );
  }

  Widget _bar(BuildContext context, double t) {
    final full = size ?? (back ? 25 : 29);
    return DecoratedBox(
      decoration: BoxDecoration(
        // Only fades in once the page is moving, so a page at rest reads as
        // one surface instead of a bar stuck over a list.
        color: AppColors.background.withValues(alpha: 0.86 * t),
        border: Border(
          bottom: BorderSide(color: AppColors.hairline.withValues(alpha: t)),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 8 - 2 * t, 20, 14 - 6 * t),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (back) ...[
              GlassIconButton(
                icon: Icons.arrow_back_rounded,
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
                tooltip: 'Back',
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (eyebrow != null)
                    ClipRect(
                      child: Align(
                        alignment: Alignment.topLeft,
                        heightFactor: 1 - t,
                        child: Opacity(
                          opacity: (1 - t * 1.6).clamp(0.0, 1.0),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              eyebrow!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.eyebrow(
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Text(
                    title.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.display(full - (full - 19) * t),
                  ),
                ],
              ),
            ),
            for (final a in actions) ...[const SizedBox(width: 8), a],
          ],
        ),
      ),
    );
  }
}

/// A round, faintly-lit icon button — the only chrome on most headers.
/// A header action: a plain icon with a 44 pt tap target and a tooltip.
///
/// The glass bubble is gone. A row of circles at the top of every screen
/// was reading as three more buttons competing with the page's real one,
/// and an icon on its own is what every premium app puts up there.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.badge = 0,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final int badge;

  /// Tints the icon brand indigo, for a filter that is currently on.
  final bool active;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    tooltip: tooltip,
    iconSize: 24,
    color: active ? AppColors.primaryDark : AppColors.ink,
    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    padding: EdgeInsets.zero,
    icon: badge > 0
        ? Badge(label: Text(badge > 9 ? '9+' : '$badge'), child: Icon(icon))
        : Icon(icon),
  );
}

/// A section heading: sentence case, reading size, with whatever the
/// caller passes aligned to the right of it.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.label, {super.key, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
    child: Row(
      children: [
        Text(
          // Sentence case at reading size, not a 11.5 pt capital eyebrow.
          label,
          style: AppType.body(
            15,
            weight: FontWeight.w600,
            color: AppColors.ink,
          ),
        ),
        const Spacer(),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    ),
  );
}

/// One number with a label under it. Several of these sit in a row across
/// the top of most screens.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    this.note,
    this.color,
    this.onTap,
  });

  final String value;
  final String label;

  /// Optional second line under the label, for the denominator or a caveat.
  final String? note;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppSurface(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    radius: 16,
    shadow: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: AppType.numeral(30, color: color)),
        const SizedBox(height: 6),
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.body(12.5, color: AppColors.inkMuted),
        ),
        if (note != null) ...[
          const SizedBox(height: 3),
          Text(
            note!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(11.5),
          ),
        ],
      ],
    ),
  );
}

/// A short message in a tinted box: an error, a warning, a note. Used instead
/// of a snackbar when the message belongs next to the thing it is about.
class NoticeBox extends StatelessWidget {
  const NoticeBox({
    super.key,
    required this.message,
    this.icon = Icons.error_outline_rounded,
    this.color,
    this.onRetry,
  });

  final String message;
  final IconData icon;
  final Color? color;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.danger;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        border: Border.all(color: c.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: c),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppType.body(13.5, color: AppColors.ink),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// A titled group of fields on a form.
class FormSection extends StatelessWidget {
  const FormSection({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppType.body(
                  16,
                  weight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: AppType.body(13)),
              ],
            ],
          ),
        ),
        AppSurface(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    ),
  );
}

/// The sticky bottom bar that holds a screen's one primary button.
///
/// Always in the same place on every screen, so the answer to "what do I
/// press" never moves.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    // A plain bar: card colour and one hairline. The fade-out gradient
    // was there to make the button look like it floated, which is the
    // thing that made it look generated.
    decoration: BoxDecoration(
      color: AppColors.card,
      border: Border(top: BorderSide(color: AppColors.hairline)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: child,
      ),
    ),
  );
}

/// The brand backdrop every page sits on: an indigo wash at the top left, a
/// violet one at the right, and faint lanes curving out of the top corner.
///
/// The first version of this was two gradients at 9% and 17% alpha, which on
/// a near-black page amounts to nothing — the app read as a stack of dark
/// rectangles on a darker rectangle. Colour on a dark UI has to be committed
/// to or left out; half of it just looks like a rendering fault.
class Aurora extends StatelessWidget {
  const Aurora({super.key, this.child, this.hero = false});

  final Widget? child;

  /// Hero screens — sign-in, the check-in you just finished, the splash —
  /// get the grid and the glows. Dense lists do not: a readiness number has
  /// to be read at a glance against whatever is behind it, and a wash of
  /// indigo under thirty rows costs more legibility than it buys character.
  final bool hero;

  @override
  Widget build(BuildContext context) {
    if (!hero) {
      return DecoratedBox(
        decoration: BoxDecoration(color: AppColors.background),
        child: child,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.background,
        gradient: RadialGradient(
          center: const Alignment(0.9, -1.0),
          radius: 1.3,
          colors: [
            AppColors.primary.withValues(alpha: 0.06),
            AppColors.background.withValues(alpha: 0),
          ],
          stops: const [0, 1],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-1.0, 1.0),
            radius: 1.2,
            colors: [
              AppColors.sky.withValues(alpha: 0.04),
              AppColors.background.withValues(alpha: 0),
            ],
            stops: const [0, 1],
          ),
        ),
        child: CustomPaint(
          painter: const _GridPainter(),
          // Decoration behind the page, not something the page has to make
          // room for.
          child: child,
        ),
      ),
    );
  }
}

/// The website's grid: hairline rules every 44 logical pixels, at an opacity
/// low enough that you notice it only once it is gone.
class _GridPainter extends CustomPainter {
  const _GridPainter();

  static const double _step = 44;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.022);
    for (var x = _step; x < size.width; x += _step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = _step; y < size.height; y += _step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}

/// How far the page under this scaffold has been scrolled, published so the
/// header above the list can shrink with it. [AppHeader] is the only thing
/// that reads it.
class ScrollDepth extends InheritedNotifier<ValueNotifier<double>> {
  const ScrollDepth({
    super.key,
    required ValueNotifier<double> depth,
    required super.child,
  }) : super(notifier: depth);

  static ValueNotifier<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ScrollDepth>()?.notifier;
}

/// The page frame: the background wash, the safe area, a pull-to-refresh if
/// the screen has something to refresh, and an optional sticky bar at the
/// bottom.
class AppScaffold extends ConsumerStatefulWidget {
  const AppScaffold({
    super.key,
    required this.child,
    this.header,
    this.bottomBar,
    this.floatingNav = false,
    // On by default. A flat near-black behind a stack of dark cards was
    // the main reason this looked template-made next to the website; the
    // grid and glows are faint enough not to fight a readiness number.
    this.hero = true,
    this.onRefresh,
  });

  final Widget child;

  /// The page title, pinned above the list rather than scrolling off with
  /// it, so there is always something saying which screen this is.
  final Widget? header;
  final Widget? bottomBar;

  /// Leaves room at the bottom for the floating tab bar.
  final bool floatingNav;

  /// Draws the grid and the glows behind the page. Off for lists.
  final bool hero;
  final Future<void> Function()? onRefresh;

  @override
  ConsumerState<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends ConsumerState<AppScaffold> {
  /// Capped at the distance the header takes to collapse, so the value stays
  /// cheap to compare and the header stops rebuilding once it is small.
  static const _collapseOver = 54.0;

  final _depth = ValueNotifier<double>(0);
  final _scroll = ScrollController();

  @override
  void dispose() {
    _depth.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toTop() {
    // A screen with two vertical lists would attach both to this controller
    // and `offset` would be ambiguous. Rather than guess, do nothing.
    if (!_scroll.hasClients || _scroll.positions.length != 1) return;
    if (_scroll.offset <= 0) return;
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  bool _onScroll(ScrollNotification n) {
    // Only the page itself. A sport filter or a week strip scrolling
    // sideways inside the page must not move the title.
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    _depth.value = n.metrics.pixels.clamp(0.0, _collapseOver);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tabReselectProvider, (_, _) => _toTop());
    Widget body = widget.child;
    if (widget.onRefresh != null) {
      body = RefreshIndicator(
        onRefresh: widget.onRefresh!,
        color: AppColors.primaryDark,
        backgroundColor: AppColors.card,
        child: body,
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Aurora(
        hero: widget.hero,
        child: SafeArea(
          bottom: false,
          child: ScrollDepth(
            depth: _depth,
            child: PrimaryScrollController(
              controller: _scroll,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: Column(
                  children: [
                    ?widget.header,
                    Expanded(child: body),
                    ?widget.bottomBar,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bumped when the tab already open is tapped again. [AppScaffold] listens
/// and takes its list back to the top, which is the one thing everybody
/// expects that second tap to do.
class TabReselect extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final tabReselectProvider = NotifierProvider<TabReselect, int>(TabReselect.new);

/// Trailing padding under the last row of a scrolling tab screen.
///
/// Now that the tab bar is a real bottomNavigationBar rather than a
/// floating one, the Scaffold already reserves its height and the gesture
/// inset. This is only the breathing room under the final row -- it used
/// to be 88, and leaving it there double-padded every list by a bar.
double navInset(BuildContext context) => 16;

class FloatingBlurBar extends StatelessWidget {
  const FloatingBlurBar({super.key, required this.child});

  final Widget child;

  /// Deliberately not a BackdropFilter. Blur behind a bar that sits over a
  /// scrolling list is expensive on the phones our academies actually own,
  /// and Impeller on OpenGLES composites it in the wrong place: on the
  /// Android emulator the bar's contents ghost near the top of the screen.
  /// A near-opaque fill on a near-black page looks the same and is always
  /// where it should be.
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Palette.nav.card.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: AppColors.outline),
      boxShadow: const [
        BoxShadow(
          color: Brand.shadowDeep,
          blurRadius: 26,
          offset: Offset(0, 10),
        ),
      ],
    ),
    child: ClipRRect(borderRadius: BorderRadius.circular(26), child: child),
  );
}

/// An inset group of rows under a small label, separated by hairlines.
///
/// Settings and legal pages are lists of one-line decisions. Giving each its
/// own floating card, as the rest of the app does, turns a short list into a
/// long scroll of boxes; grouping them reads as one object you run your eye
/// down.
class GroupedSection extends StatelessWidget {
  const GroupedSection({
    super.key,
    this.title,
    this.footer,
    this.indent = 64,
    required this.children,
  });

  final String? title;
  final String? footer;

  /// Where the hairlines start. 64 clears a row's icon tile; rows without
  /// one want about 16.
  final double indent;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 9),
            child: Text(
              title!,
              style: AppType.body(
                15,
                weight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.outline),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: indent,
                      color: AppColors.hairline,
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 9, 4, 0),
            child: Text(footer!, style: AppType.body(12)),
          ),
      ],
    ),
  );
}

/// One row inside a [GroupedSection]: icon, title, optional note or value,
/// and a chevron when it goes somewhere.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.placeholder,
    this.iconColour,
  });

  final IconData? icon;
  final String title;
  final String? subtitle;

  /// Shown under the title in the row's main style, for detail rows where
  /// the title is really a label.
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  /// Shown muted when [value] is empty, e.g. "Not set".
  final String? placeholder;
  final Color? iconColour;

  @override
  Widget build(BuildContext context) {
    final colour = destructive ? AppColors.danger : AppColors.ink;
    final hasValue = value != null && value!.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: AppColors.primary.withValues(alpha: 0.08),
        highlightColor: AppColors.primary.withValues(alpha: 0.05),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 58),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 11, 12, 11),
            child: Row(
              children: [
                if (icon != null) ...[
                  IconTile(
                    icon: icon!,
                    tint: destructive
                        ? AppColors.danger
                        : (iconColour ?? AppColors.primaryDark),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: value == null
                            ? AppType.body(
                                15,
                                weight: FontWeight.w600,
                                color: colour,
                              )
                            : AppType.body(13, color: AppColors.inkMuted),
                      ),
                      if (value != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          hasValue ? value! : (placeholder ?? '—'),
                          style: AppType.body(
                            15,
                            weight: FontWeight.w600,
                            color: hasValue
                                ? AppColors.ink
                                : AppColors.inkFaint,
                          ),
                        ),
                      ],
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: AppType.body(12.5)),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                if (onTap != null && trailing == null)
                  Icon(Icons.chevron_right_rounded, color: AppColors.inkFaint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Initials on a tinted disc, ringed in the colour of whatever the person's
/// number says about them. On a roster of sixty, the ring is what you scan.
/// Six gradient pairs from the website palette. An athlete keeps the same
/// one for good, and two names sitting next to each other usually differ,
/// so a list of twenty reads as twenty people rather than twenty letters.
const _avatarPairs = <List<Color>>[
  [Color(0xFF6366F1), Color(0xFF8B5CF6)],
  [Color(0xFF4F46E5), Color(0xFF60A5FA)],
  [Color(0xFF8B5CF6), Color(0xFFA78BFA)],
  [Color(0xFF0EA5E9), Color(0xFF6366F1)],
  [Color(0xFF7C3AED), Color(0xFF4F46E5)],
  [Color(0xFF3B82F6), Color(0xFF818CF8)],
];

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.size = 46,
    this.ring,
    this.dim = false,
    this.sport,
  });

  final String name;
  final double size;

  /// Status colour, drawn as a thin arc around the disc. The score beside
  /// it already carries the number; this is the glance version, and it is
  /// the only place the status is coloured in a row.
  final Color? ring;

  /// Nothing known about this person yet, so the disc recedes.
  final bool dim;

  /// Shown as a small badge at the bottom right. Left off in a
  /// single-sport academy, where every badge would be the same.
  final String? sport;

  @override
  Widget build(BuildContext context) {
    final seed = name.codeUnits.fold<int>(
      7,
      (a, c) => (a * 31 + c) & 0x7fffffff,
    );
    final pair = _avatarPairs[seed % _avatarPairs.length];
    final disc = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dim ? [Brand.fill08, Brand.fill03] : [pair[0], pair[1]],
        ),
      ),
      child: Text(
        Fmt.initials(name),
        style: AppType.body(
          size * 0.36,
          weight: FontWeight.w700,
          color: dim ? AppColors.inkFaint : Colors.white,
        ),
      ),
    );

    return SizedBox(
      width: size + 7,
      height: size + 7,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            child: ring == null
                ? disc
                : CustomPaint(
                    painter: _RingArc(ring!),
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: disc,
                    ),
                  ),
          ),
          if (sport != null && sport!.isNotEmpty)
            Positioned(
              right: 0,
              bottom: 0,
              child: SportChip(sport: sport!, compact: true, size: 20),
            ),
        ],
      ),
    );
  }
}

/// A three-quarter arc rather than a full circle. A closed ring reads as a
/// border and disappears; a gap makes it a gauge.
class _RingArc extends CustomPainter {
  const _RingArc(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(1.1, 1.1, size.width - 2.2, size.height - 2.2);
    canvas.drawArc(
      rect,
      -math.pi * 0.72,
      math.pi * 1.62,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = colour,
    );
  }

  @override
  bool shouldRepaint(_RingArc old) => old.colour != colour;
}

/// A coloured dot and a word. Lighter than a pill, for statuses inside rows
/// where a pill would fight the name next to it.
class StatusText extends StatelessWidget {
  const StatusText({
    super.key,
    required this.label,
    required this.color,
    this.size = 12.5,
  });

  final String label;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.body(size, weight: FontWeight.w600, color: color),
        ),
      ),
    ],
  );
}

/// A small label over a value. The pair that fills tickets and stat rows.
class LabelValue extends StatelessWidget {
  const LabelValue({
    super.key,
    required this.label,
    required this.value,
    this.valueWidget,
    this.color,
  });

  final String label;
  final String value;
  final Widget? valueWidget;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label.toUpperCase(), style: AppType.eyebrow(size: 9.5)),
      const SizedBox(height: 4),
      valueWidget ??
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.numeral(22, color: color ?? AppColors.ink),
          ),
    ],
  );
}

/// Big numbers in a row, each counting up as it appears.
class StatsRow extends StatelessWidget {
  const StatsRow({super.key, required this.stats, this.size = 30});

  final List<(String value, String label, Color? colour)> stats;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (value, label, colour) in stats)
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CountUp(value, style: AppType.numeral(size, color: colour)),
              const SizedBox(height: 3),
              Text(
                label.toUpperCase(),
                maxLines: 2,
                style: AppType.eyebrow(size: 9.5),
              ),
            ],
          ),
        ),
    ],
  );
}

/// A number that counts up the first time it appears, and animates when it
/// changes. Anything that is not a number is shown as it is, so '—' stays
/// '—' instead of becoming a zero.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, this.style});

  final String value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(value);
    if (n == null) return Text(value, style: style);
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: n),
      duration: Duration(milliseconds: n == 0 ? 1 : 650),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('$v', style: style),
    );
  }
}

/// A stub: two halves split by a perforated line with a punch taken out of
/// each edge. The weekly report is the one thing in here an athlete might
/// screenshot and send to a parent, so it is the one thing shaped like an
/// object rather than a card.
///
/// [notchColor] has to match whatever the card is sitting on, because the
/// punches are drawn, not cut.
class TicketCard extends StatelessWidget {
  const TicketCard({
    super.key,
    required this.top,
    required this.bottom,
    this.notchColor,
    this.borderColor,
    this.onTap,
  });

  final Widget top;
  final Widget bottom;
  final Color? notchColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PressScale(
    enabled: onTap != null,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor ?? AppColors.hairline),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Brand.fill08, Brand.fill02],
        ),
        boxShadow: const [
          BoxShadow(
            color: Brand.shadowSoft,
            blurRadius: 26,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              top,
              SizedBox(
                height: 22,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 18,
                      right: 18,
                      top: 10.5,
                      child: CustomPaint(
                        painter: _DashPainter(AppColors.stroke),
                        size: const Size.fromHeight(1),
                      ),
                    ),
                    Positioned(
                      left: -11,
                      top: 0,
                      child: _Notch(notchColor ?? AppColors.background),
                    ),
                    Positioned(
                      right: -11,
                      top: 0,
                      child: _Notch(notchColor ?? AppColors.background),
                    ),
                  ],
                ),
              ),
              bottom,
            ],
          ),
        ),
      ),
    ),
  );
}

class _Notch extends StatelessWidget {
  const _Notch(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    for (double x = 0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 0), Offset(x + 5, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
