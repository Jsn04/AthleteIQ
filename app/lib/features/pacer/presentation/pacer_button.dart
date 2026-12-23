import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/tw.dart';
import '../../../core/widgets/motion.dart' show PressScale, stillness;
import '../../auth/application/auth_providers.dart';
import 'pacer_chat.dart';
import 'pixel_skater.dart';

/// Pacer in the bottom corner of every portal page. A tap opens the chat.
class PacerButton extends ConsumerWidget {
  const PacerButton({super.key, this.about = '', this.lift});

  final String about;

  /// How far up from the bottom, for a page with tabs under it.
  final double? lift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider);
    // Out of the way while somebody types: he would cover the button they
    // are about to press.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (me == null || me.needsRole || typing) return const SizedBox.shrink();
    return AnimatedPositioned(
      duration: Duration(milliseconds: stillness(context) ? 0 : 280),
      curve: Curves.easeOutCubic,
      right: 18,
      bottom: lift ?? 18 + MediaQuery.viewPaddingOf(context).bottom,
      // He stays where he is while the page changes behind him.
      child: Hero(
        tag: 'pacer',
        child: Semantics(
          container: true,
          button: true,
          label: 'Ask Pacer',
          excludeSemantics: true,
          onTap: () => _open(context),
          child: PressScale(
            scale: .92,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _open(context),
              child: SizedBox(
                width: 54,
                height: 54,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Tw.navy,
                        shape: BoxShape.circle,
                        border: Border.all(color: Tw.indigo500, width: 2.5),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x99000000),
                            blurRadius: 28,
                            spreadRadius: -6,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: const PixelSkater(),
                    ),
                    Positioned(top: -5, right: -5, child: _bubble()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bubble() => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      border: Border.all(color: Tw.indigo500, width: 2),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          Container(
            width: 3,
            height: 3,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: const BoxDecoration(
              color: Color(0xFF312E81),
              shape: BoxShape.circle,
            ),
          ),
      ],
    ),
  );

  void _open(BuildContext context) {
    HapticFeedback.selectionClick();
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: Duration(
          milliseconds: stillness(context) ? 0 : 320,
        ),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (context, _, _) => PacerChat(about: about),
        // He opens out of the corner he stands in.
        transitionsBuilder: (context, t, _, child) {
          final v = CurvedAnimation(
            parent: t,
            curve: const Cubic(.2, .8, .2, 1),
          );
          return FadeTransition(
            opacity: v,
            child: ScaleTransition(
              alignment: Alignment.bottomRight,
              scale: Tween(begin: .9, end: 1.0).animate(v),
              child: child,
            ),
          );
        },
      ),
    );
  }
}
