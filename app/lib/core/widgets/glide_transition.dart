import 'package:material_ui/material_ui.dart';

/// Android page transition: the new page slides a short distance and fades
/// in, the old one eases back. Shorter and flatter than Material's default,
/// which feels heavy on a screen the coach taps through forty times a day.
class GlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const GlidePageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 210);

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext? context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final enter = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );
    final leave = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: enter,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0.055, 0),
          end: Offset.zero,
        ).animate(enter),
        child: SlideTransition(
          position: Tween(
            begin: Offset.zero,
            end: const Offset(-0.035, 0),
          ).animate(leave),
          child: child,
        ),
      ),
    );
  }
}
