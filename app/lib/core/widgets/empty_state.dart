import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// What a screen shows when there is nothing to show. Says what is missing
/// and what to do about it — never just "No data".
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.tint,
    this.message,
    this.action,
  });

  final IconData icon;

  /// Colours the mark. Defaults to the brand indigo; pass the sport's or the
  /// metric's colour where the empty screen is about one of those.
  final Color? tint;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(36, 48, 36, 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Concentric rings behind the mark, the same shape the readiness
          // ring draws. An empty screen is still one of ours.
          SizedBox(
            width: 148,
            height: 100,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(148, 100),
                  painter: _HaloPainter(tint ?? AppColors.primaryDark),
                ),
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        (tint ?? AppColors.primaryDark).withValues(alpha: 0.20),
                        (tint ?? AppColors.primaryDark).withValues(alpha: 0.05),
                      ],
                    ),
                    border: Border.all(
                      color: (tint ?? AppColors.primaryDark).withValues(
                        alpha: 0.32,
                      ),
                    ),
                  ),
                  child: Icon(
                    icon,
                    color: tint ?? AppColors.primaryDark,
                    size: 29,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: AppType.display(20)),
          if (message != null) ...[
            const SizedBox(height: 8),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: AppType.body(13.5),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    ),
  );
}

/// Faint rings spreading out from the mark, echoing the readiness ring.
class _HaloPainter extends CustomPainter {
  const _HaloPainter(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(
        centre,
        40.0 + i * 16,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = colour.withValues(alpha: 0.16 / i),
      );
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.colour != colour;
}
