import 'package:material_ui/material_ui.dart';

import 'web_kit.dart';

/// Pick one from a list, as the site's drop-downs do.
Future<T?> pickOne<T>(
  BuildContext context, {
  required List<T> options,
  required String Function(T) label,
  T? current,
}) => showWebModal<T>(
  context,
  padding: const EdgeInsets.symmetric(vertical: 8),
  builder: (context) => Column(
    children: [
      for (final o in options)
        Semantics(
          container: true,
          button: true,
          selected: o == current,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(o),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              color: o == current ? Tw.gray700 : null,
              child: Text(
                label(o),
                style: tx(
                  14,
                  o == current ? Colors.white : Tw.gray300,
                  weight: o == current ? bold : FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
    ],
  ),
);

/// The closed drop-down.
class WebSelect<T> extends StatelessWidget {
  const WebSelect({
    super.key,
    required this.value,
    required this.options,
    required this.label,
    required this.onChanged,
    this.fill = Tw.gray900,
    this.border = Tw.gray600,
    this.name,
  });

  final T value;
  final List<T> options;
  final String Function(T) label;

  /// Null when the choice is fixed.
  final ValueChanged<T>? onChanged;
  final Color fill;
  final Color border;

  /// What is being chosen, for a screen reader.
  final String? name;

  @override
  Widget build(BuildContext context) => FieldBox(
    text: label(value),
    name: name,
    fill: fill,
    border: border,
    icon: onChanged == null ? null : Icons.keyboard_arrow_down_rounded,
    onTap: onChanged == null
        ? null
        : () async {
            final got = await pickOne(
              context,
              options: options,
              label: label,
              current: value,
            );
            if (got != null) onChanged!(got);
          },
  );
}

/// A box that looks like an input and opens a picker.
class FieldBox extends StatelessWidget {
  const FieldBox({
    super.key,
    required this.text,
    required this.onTap,
    this.name,
    this.icon,
    this.fill = Tw.gray800,
    this.border = Tw.gray700,
  });

  final String text;
  final String? name;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color fill;
  final Color border;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: name,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? .6 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tx(14, Colors.white),
                ),
              ),
              if (icon != null) Icon(icon, size: 18, color: Tw.gray400),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The site's `alert()`.
Future<void> say(BuildContext context, String text) => showWebModal<void>(
  context,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(text, style: tx(14, Tw.gray200)),
      const SizedBox(height: 20),
      Align(
        alignment: Alignment.centerRight,
        child: WebButton(
          'OK',
          onTap: () => Navigator.of(context).pop(),
          fill: Tw.indigo600,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        ),
      ),
    ],
  ),
);

/// `bg-red-500/10 border-red-500/20` with the reason inside.
class WebError extends StatelessWidget {
  const WebError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Tw.red500.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Tw.red500.withValues(alpha: .2)),
      ),
      child: Text('⚠️ $text', style: tx(14, Tw.red400, weight: bold)),
    ),
  );
}

/// One option in a row of them. Unlit it is an outline; lit it wears its
/// own colour at the site's 15%.
class Pill extends StatelessWidget {
  const Pill(
    this.label, {
    super.key,
    required this.on,
    required this.onTap,
    this.edge = Tw.purple500,
    this.colour = Tw.purple300,
    this.size = 14,
    this.solid = false,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final Color edge;
  final Color colour;
  final double size;

  /// Filled with purple when lit, as the session planner's are.
  final bool solid;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    child: WebButton(
      label,
      onTap: onTap,
      size: size,
      fill: solid
          ? (on ? Tw.purple600 : Tw.gray800)
          : (on ? edge.withValues(alpha: .15) : Colors.transparent),
      border: on ? edge.withValues(alpha: solid ? 1 : .7) : Tw.gray700,
      colour: on
          ? (solid ? Colors.white : colour)
          : (solid ? Tw.gray400 : Tw.gray500),
    ),
  );
}

/// The ring that turns while a purple page loads.
class Spinner extends StatelessWidget {
  const Spinner({super.key, this.colour = Tw.purple500, this.size = 32});

  final Color colour;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CircularProgressIndicator(
      strokeWidth: size / 16,
      color: colour,
      backgroundColor: colour.withValues(alpha: .3),
    ),
  );
}
