import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/web/nav.dart';
import '../../../../core/web/web_kit.dart';
import '../../../checkin/presentation/widgets/chips.dart' show DropIn;

/// A dot that keeps sending out a ring.
class PingDot extends StatefulWidget {
  const PingDot({super.key, this.colour = Tw.emerald500, this.size = 8});

  final Color colour;
  final double size;

  @override
  State<PingDot> createState() => _PingDotState();
}

class _PingDotState extends State<PingDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox.square(
      dimension: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final t = const Cubic(0, 0, .2, 1).transform(_c.value);
              return Transform.scale(
                scale: 1 + t,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.colour.withValues(alpha: .75 * (1 - t)),
                  ),
                ),
              );
            },
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.colour,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The top of the coach's and trainer's pages: the name, who is signed in,
/// the day, and a menu with everywhere else to go.
class PortalHeader extends ConsumerStatefulWidget {
  const PortalHeader({
    super.key,
    required this.role,
    required this.academy,
    required this.links,
    this.roleColour = Tw.purple400,
    this.live,
  });

  final String role;
  final Color roleColour;
  final String academy;

  /// When the numbers were last read.
  final DateTime? live;

  /// Label, what it does, its fill if it has one, and whether it is on.
  final List<(String, VoidCallback, Color?, bool)> links;

  @override
  ConsumerState<PortalHeader> createState() => _PortalHeaderState();
}

class _PortalHeaderState extends ConsumerState<PortalHeader> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final live = widget.live;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      RisingTitle(
                        'AthleteIQ',
                        style: tx(
                          24,
                          Colors.white,
                          weight: black,
                          tracking: tight,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Tw.gray800,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: Tw.gray700),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const PingDot(),
                            const SizedBox(width: 8),
                            Label(
                              live == null
                                  ? 'Live'
                                  : 'Live · ${DateFormat('hh:mm a').format(live)}',
                              weight: bold,
                              colour: Tw.gray400,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Tag(
                        widget.role,
                        colour: widget.roleColour,
                        size: 12,
                        weight: black,
                        tracking: wider,
                      ),
                      Tag(
                        widget.academy.isEmpty ? 'Academy' : widget.academy,
                        colour: Tw.gray400,
                        fill: Tw.gray800,
                        border: Tw.gray700,
                        tracking: wider,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Label(
                    DateFormat('EEEE, d MMMM').format(DateTime.now()),
                    size: 12,
                    weight: bold,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _burger(),
          ],
        ),
        if (_open) DropIn(child: _menu()),
      ],
    );
  }

  Widget _burger() => Semantics(
    container: true,
    button: true,
    label: 'Menu',
    expanded: _open,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _open = !_open),
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Tw.gray800,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Tw.gray700),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              for (final i in const [-1, 0, 1])
                AnimatedSlide(
                  duration: const Duration(milliseconds: 150),
                  offset: Offset(0, _open ? 0 : i * 4),
                  child: AnimatedRotation(
                    duration: const Duration(milliseconds: 150),
                    turns: _open ? -i / 8 : 0,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 150),
                      opacity: _open && i == 0 ? 0 : 1,
                      child: Container(width: 20, height: 2, color: Tw.gray400),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _menu() => Column(
    children: [
      const SizedBox(height: 4),
      for (final (label, go, fill, on) in widget.links)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: WebButton(
            label,
            onTap: !on
                ? null
                : () {
                    setState(() => _open = false);
                    go();
                  },
            fill: fill ?? Tw.gray800,
            size: 14,
            wide: true,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: WebButton(
          'Logout',
          onTap: () => logout(ref),
          colour: Tw.rose500,
          border: Tw.rose500.withValues(alpha: .2),
          size: 14,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    ],
  );
}
