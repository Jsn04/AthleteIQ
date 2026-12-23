import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/immersive.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../messages/application/messages_providers.dart';

/// The tab bar shared by both sides of the app. The branches are the same
/// five; what each one opens depends on whether a coach or an athlete is
/// holding the phone.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  StatefulNavigationShell get shell => widget.shell;

  /// The bar slides away while scrolling down a long squad list and comes
  /// back on the way up.
  bool _visible = true;

  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final show = switch (n.direction) {
      ScrollDirection.forward => true,
      ScrollDirection.reverse => n.metrics.pixels <= 0,
      ScrollDirection.idle => _visible || n.metrics.pixels <= 0,
    };
    if (show != _visible) setState(() => _visible = show);
    return false;
  }

  void _select(int index) {
    final again = index == shell.currentIndex;
    HapticFeedback.selectionClick();
    if (!_visible) setState(() => _visible = true);
    if (again) {
      // Tapping the open tab goes back to the top of its list rather than
      // rebuilding the branch under the coach's thumb.
      ref.read(tabReselectProvider.notifier).bump();
      return;
    }
    shell.goBranch(index);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final coach = session?.isCoach ?? false;
    final gym = session?.isGym ?? false;
    final unread = ref.watch(unreadCountProvider);

    final items = coach
        ? [
            _NavItem(
              Icons.groups_outlined,
              Icons.groups_rounded,
              gym ? 'Floor' : 'Squad',
            ),
            const _NavItem(
              Icons.person_search_outlined,
              Icons.person_search_rounded,
              'People',
            ),
            _NavItem(
              gym
                  ? Icons.receipt_long_outlined
                  : Icons.playlist_add_check_outlined,
              gym
                  ? Icons.receipt_long_rounded
                  : Icons.playlist_add_check_rounded,
              // A gym marks people in from the floor rows now, so this tab
              // reads the log back instead of being a second way to do it.
              gym ? 'Sessions' : 'Log',
            ),
            const _NavItem(
              Icons.event_note_outlined,
              Icons.event_note_rounded,
              'Plan',
            ),
            _NavItem(
              Icons.forum_outlined,
              Icons.forum_rounded,
              'Inbox',
              badge: unread,
            ),
          ]
        : [
            const _NavItem(Icons.bolt_outlined, Icons.bolt_rounded, 'Today'),
            const _NavItem(
              Icons.add_task_outlined,
              Icons.add_task_rounded,
              'Check in',
            ),
            const _NavItem(
              Icons.summarize_outlined,
              Icons.summarize_rounded,
              'Report',
            ),
            const _NavItem(
              Icons.self_improvement_outlined,
              Icons.self_improvement_rounded,
              'MindLab',
            ),
            _NavItem(
              Icons.forum_outlined,
              Icons.forum_rounded,
              'Inbox',
              badge: unread,
            ),
          ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: NotificationListener<UserScrollNotification>(
        onNotification: _onScroll,
        child: shell,
      ),
      // A standard Material 3 bar, sitting on the page rather than
      // floating over it: solid card colour, a hairline on top, a neutral
      // indicator instead of a brand blob. extendBody is gone with it,
      // which is what used to hide the last row of every list.
      // Hidden while a screen is immersive (a MindLab session).
      bottomNavigationBar: ValueListenableBuilder<bool>(
        valueListenable: immersiveMode,
        builder: (context, immersive, bar) => ClipRect(
          child: AnimatedAlign(
            duration: stillness(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            heightFactor: _visible && !immersive ? 1 : 0,
            child: bar,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.hairline)),
          ),
          child: NavigationBar(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: _select,
            destinations: [
              for (final item in items)
                NavigationDestination(
                  icon: item.badge > 0
                      ? Badge(
                          label: Text(item.badge > 9 ? '9+' : '${item.badge}'),
                          child: Icon(item.icon),
                        )
                      : Icon(item.icon),
                  selectedIcon: item.badge > 0
                      ? Badge(
                          label: Text(item.badge > 9 ? '9+' : '${item.badge}'),
                          child: Icon(item.activeIcon),
                        )
                      : Icon(item.activeIcon),
                  label: item.label,
                  tooltip: item.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.icon, this.activeIcon, this.label, {this.badge = 0});

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badge;
}
