import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/motion.dart' show PressScale, stillness;
import 'kit.dart';

/// One choice out of a short list, from the bottom of the screen.
Future<T?> pickOne<T>(
  BuildContext context, {
  required List<T> options,
  required String Function(T) label,
  T? current,
  String? title,
}) => showSheet<T>(
  context,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null) SheetHeader(title),
      for (final o in options)
        Semantics(
          button: true,
          selected: o == current,
          child: PressScale(
            scale: .985,
            onTap: () => Navigator.of(context).pop(o),
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: o == current
                    ? Tw.indigo500.withValues(alpha: .14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label(o),
                      style: tx(
                        16,
                        o == current ? Tw.indigo400 : Tw.ink,
                        weight: o == current ? semibold : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (o == current)
                    Icon(Icons.check_rounded, size: 20, color: Tw.indigo400),
                ],
              ),
            ),
          ),
        ),
    ],
  ),
);

/// A box that shows the picked option and opens the list.
class AppSelect<T> extends StatelessWidget {
  const AppSelect({
    super.key,
    required this.value,
    required this.options,
    required this.label,
    required this.onChanged,
    this.name,
  });

  final T value;
  final List<T> options;
  final String Function(T) label;
  final ValueChanged<T>? onChanged;

  /// What is being chosen, for the list's title and a screen reader.
  final String? name;

  @override
  Widget build(BuildContext context) => FieldBox(
    text: label(value),
    name: name == null ? null : '$name: ${label(value)}',
    icon: Icons.expand_more_rounded,
    onTap: onChanged == null
        ? null
        : () async {
            final got = await pickOne(
              context,
              options: options,
              label: label,
              current: value,
              title: name,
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
  });

  final String text;
  final String? name;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: name,
    child: PressScale(
      enabled: onTap != null,
      scale: .985,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? .6 : 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Tw.gray850,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tx(15.5, Tw.ink),
                ),
              ),
              if (icon != null) Icon(icon, size: 20, color: Tw.gray500),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Something to read and close.
Future<void> say(BuildContext context, String text) => showSheet<void>(
  context,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 22),
        child: Text(text, style: tx(16, Tw.gray200, height: 1.5)),
      ),
      AppButton(
        'OK',
        onTap: () => Navigator.of(context).pop(),
        fill: Tw.indigo600,
        wide: true,
      ),
    ],
  ),
);

/// Asks before something that is hard to take back.
Future<bool> sure(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  bool danger = false,
}) async =>
    await showSheet<bool>(
      context,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: tx(21, Tw.ink, weight: bold, tracking: tight, height: 1.3),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: tx(15, Tw.gray400, height: 1.5),
          ),
          const SizedBox(height: 24),
          AppButton(
            yes,
            onTap: () => Navigator.of(context).pop(true),
            fill: danger ? Tw.red600 : Tw.indigo600,
            wide: true,
          ),
          const SizedBox(height: 10),
          AppButton(
            'Cancel',
            onTap: () => Navigator.of(context).pop(false),
            colour: Tw.gray400,
            wide: true,
          ),
        ],
      ),
    ) ??
    false;

/// What went wrong with a form.
class FormError extends StatelessWidget {
  const FormError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Tw.red500.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 19, color: Tw.red400),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: tx(14, Tw.red400, weight: FontWeight.w500, height: 1.4),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One of several on/off choices.
class Choice extends StatelessWidget {
  const Choice(
    this.label, {
    super.key,
    required this.on,
    required this.onTap,
    this.colour = Tw.indigo600,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final Color colour;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: on,
    child: PressScale(
      scale: .95,
      haptic: HapticFeedback.selectionClick,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Duration(milliseconds: stillness(context) ? 0 : 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        decoration: BoxDecoration(
          color: on ? colour : Tw.gray850,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          label,
          style: tx(
            14,
            on ? Colors.white : Tw.gray300,
            weight: semibold,
            height: 1.2,
          ),
        ),
      ),
    ),
  );
}

/// A password box with an eye to check what was typed.
class PasswordInput extends StatefulWidget {
  const PasswordInput({
    super.key,
    required this.controller,
    required this.label,
    this.hint = '',
    this.error,
    this.onSubmitted,
    this.autofocus = false,
    this.autofill,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final String? error;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final Iterable<String>? autofill;

  @override
  State<PasswordInput> createState() => _PasswordInputState();
}

class _PasswordInputState extends State<PasswordInput> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) => AppInput(
    controller: widget.controller,
    label: widget.label,
    hint: widget.hint,
    icon: Icons.lock_outline_rounded,
    obscure: !_shown,
    autofocus: widget.autofocus,
    autofill: widget.autofill,
    error: widget.error,
    action: TextInputAction.done,
    onSubmitted: widget.onSubmitted,
    suffix: IconButton(
      tooltip: _shown ? 'Hide password' : 'Show password',
      onPressed: () => setState(() => _shown = !_shown),
      icon: Icon(
        _shown ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        size: 20,
        color: Tw.gray500,
      ),
    ),
  );
}

/// The ring that turns while something loads.
class Spinner extends StatelessWidget {
  const Spinner({super.key, this.colour = Tw.indigo500, this.size = 32});

  final Color colour;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CircularProgressIndicator(
      strokeWidth: size / 12,
      strokeCap: StrokeCap.round,
      color: colour,
    ),
  );
}
