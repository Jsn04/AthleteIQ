import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/pacer/presentation/pacer_button.dart';
import '../widgets/motion.dart' show PressScale, stillness;
import 'tw.dart';

/// True while a page wants the whole phone, as a MindLab session does. The
/// tabs and Pacer step aside until it is false again.
final immersive = ValueNotifier(false);

class ShellTab {
  const ShellTab({
    required this.label,
    required this.icon,
    required this.active,
    required this.page,
    this.badge = 0,
  });

  final String label;
  final IconData icon;

  /// The filled icon, while this tab is open.
  final IconData active;
  final Widget page;
  final int badge;
}

/// The middle button of the bar: the one thing this person does every day.
class ShellAction {
  const ShellAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

/// The first page of the app: tabs along the bottom in a bar that floats
/// over the page, a pill that glides to the open one, and a button in the
/// middle. The bar slides away on the way down a page and returns on the way
/// up. A tab is built when it is first opened and then kept.
class TabShell extends StatefulWidget {
  const TabShell({super.key, required this.tabs, this.action});

  final List<ShellTab> tabs;
  final ShellAction? action;

  /// Whether [context] is inside one of the tabs.
  static bool holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ShellScope>() != null;

  /// Opens another tab from inside one.
  static void go(BuildContext context, int tab) =>
      context.getInheritedWidgetOfExactType<_ShellScope>()?.shell._select(tab);

  @override
  State<TabShell> createState() => _TabShellState();
}

class _ShellScope extends InheritedWidget {
  const _ShellScope({required this.shell, required super.child});

  final _TabShellState shell;

  @override
  bool updateShouldNotify(_ShellScope old) => false;
}

class _TabShellState extends State<TabShell>
    with SingleTickerProviderStateMixin {
  late final _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    value: 1,
  );
  final _scrolls = <int, ScrollController>{};
  int _tab = 0;
  bool _bar = true;

  @override
  void dispose() {
    _enter.dispose();
    for (final c in _scrolls.values) {
      c.dispose();
    }
    immersive.value = false;
    super.dispose();
  }

  void _select(int tab) {
    if (tab < 0 || tab >= widget.tabs.length) return;
    HapticFeedback.selectionClick();
    if (tab == _tab) {
      // A second tap goes back to the top.
      final c = _scrolls[tab];
      if (c != null && c.hasClients) {
        c.animateTo(
          0,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
        );
      }
      if (!_bar) setState(() => _bar = true);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _tab = tab;
      _bar = true;
    });
    if (!stillness(context)) _enter.forward(from: 0);
  }

  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final show = switch (n.direction) {
      ScrollDirection.forward => true,
      ScrollDirection.reverse => n.metrics.pixels <= 0,
      ScrollDirection.idle => _bar || n.metrics.pixels <= 0,
    };
    if (show != _bar) setState(() => _bar = show);
    return false;
  }

  Widget _page(int i) {
    final on = i == _tab;
    if (on) _scrolls.putIfAbsent(i, ScrollController.new);
    // Not opened yet.
    if (!_scrolls.containsKey(i)) return const SizedBox.shrink();
    return HeroMode(
      enabled: on,
      child: TickerMode(
        enabled: on,
        child: PrimaryScrollController(
          controller: _scrolls[i]!,
          child: widget.tabs[i].page,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _tab == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && !immersive.value) _select(0);
    },
    child: _ShellScope(
      shell: this,
      child: ValueListenableBuilder(
        valueListenable: immersive,
        child: NotificationListener<UserScrollNotification>(
          onNotification: _onScroll,
          child: AnimatedBuilder(
            animation: _enter,
            builder: (_, child) {
              final t = Curves.easeOutCubic.transform(_enter.value);
              return Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, 18 * (1 - t)),
                  child: child,
                ),
              );
            },
            child: IndexedStack(
              index: _tab,
              sizing: StackFit.expand,
              children: [for (var i = 0; i < widget.tabs.length; i++) _page(i)],
            ),
          ),
        ),
        builder: (context, whole, pages) => Scaffold(
          backgroundColor: Tw.gray900,
          extendBody: true,
          body: Stack(
            children: [
              Positioned.fill(child: pages!),
              if (!whole)
                // Below the Scaffold, which adds the bar's height to the
                // padding.
                Builder(
                  builder: (context) => PacerButton(
                    lift: _bar
                        ? MediaQuery.paddingOf(context).bottom - 4
                        : MediaQuery.viewPaddingOf(context).bottom + 16,
                  ),
                ),
            ],
          ),
          bottomNavigationBar: whole
              ? null
              : AnimatedSlide(
                  offset: Offset(0, _bar ? 0 : 1.1),
                  duration: Duration(
                    milliseconds: stillness(context) ? 0 : 280,
                  ),
                  curve: Curves.easeOutCubic,
                  child: _Bar(
                    tabs: widget.tabs,
                    action: widget.action,
                    picked: _tab,
                    onPick: _select,
                  ),
                ),
        ),
      ),
    ),
  );
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.tabs,
    required this.action,
    required this.picked,
    required this.onPick,
  });

  final List<ShellTab> tabs;
  final ShellAction? action;
  final int picked;
  final ValueChanged<int> onPick;

  static const _height = 66.0;

  @override
  Widget build(BuildContext context) {
    final low = MediaQuery.viewPaddingOf(context).bottom;
    final middle = action == null ? -1 : tabs.length ~/ 2;
    final slots = tabs.length + (action == null ? 0 : 1);
    final at = action != null && picked >= middle ? picked + 1 : picked;
    return DecoratedBox(
      // The page fades out under the bar.
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Tw.gray900.withValues(alpha: 0),
            Tw.gray900.withValues(alpha: .92),
          ],
          stops: const [0, .75],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 14, 14, low > 10 ? low : 12),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: _height,
              decoration: BoxDecoration(
                color: Look.isDark ? Tw.gray850 : Tw.gray800,
                borderRadius: BorderRadius.circular(28),
                border: Look.isDark ? Border.all(color: Tw.gray600) : null,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: Look.isDark ? .45 : .12,
                    ),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final slot = box.maxWidth / slots;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: Duration(
                          milliseconds: stillness(context) ? 0 : 420,
                        ),
                        curve: const Cubic(.2, 1.1, .3, 1),
                        left: slot * at + (slot - 54) / 2,
                        top: 8,
                        width: 54,
                        height: 32,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Tw.indigo500.withValues(
                              alpha: Look.isDark ? .28 : .14,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final (i, t) in tabs.indexed) ...[
                            if (i == middle)
                              Expanded(child: Center(child: _middle())),
                            Expanded(
                              child: _TabButton(
                                tab: t,
                                on: i == picked,
                                onTap: () => onPick(i),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _middle() => Semantics(
    container: true,
    button: true,
    label: action!.label,
    excludeSemantics: true,
    onTap: action!.onTap,
    child: PressScale(
      scale: .9,
      haptic: HapticFeedback.mediumImpact,
      onTap: action!.onTap,
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF818CF8), Tw.indigo600],
          ),
          boxShadow: [
            BoxShadow(
              color: Tw.indigo600.withValues(alpha: .45),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Icon(action!.icon, color: Colors.white, size: 26),
      ),
    ),
  );
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.on, required this.onTap});

  final ShellTab tab;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: on,
    label: tab.badge > 0 ? '${tab.label}, ${tab.badge} new' : tab.label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        children: [
          const SizedBox(height: 8),
          SizedBox(
            height: 32,
            child: Center(
              child: Badge(
                isLabelVisible: tab.badge > 0,
                backgroundColor: Tw.rose500,
                textColor: Colors.white,
                label: Text(tab.badge > 9 ? '9+' : '${tab.badge}'),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  reverseDuration: const Duration(milliseconds: 90),
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(
                      scale: a.drive(Tween(begin: .55, end: 1)),
                      child: child,
                    ),
                  ),
                  child: Icon(
                    on ? tab.active : tab.icon,
                    key: ValueKey(on),
                    size: 23,
                    color: on ? Tw.indigo300 : Tw.gray500,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: tx(
              11,
              on ? Tw.ink : Tw.gray500,
              weight: on ? semibold : FontWeight.w500,
              height: 1.2,
            ),
            // A long one gets smaller rather than cut off.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tab.label,
                maxLines: 1,
                textScaler: TextScaler.noScaling,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
