import 'dart:async';

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'feedback.dart';
import 'motion.dart';

/// A labelled text field. The label sits above the box rather than floating
/// inside it, so it stays readable once the field is filled.
class LabelledField extends StatelessWidget {
  const LabelledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.maxLines = 1,
    this.validator,
    this.onSubmitted,
    this.suffix,
    this.enabled = true,
    this.autofillHints,
    this.focusNode,
    this.textInputAction,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final int maxLines;
  final String? Function(String?)? validator;
  final void Function(String)? onSubmitted;
  final Widget? suffix;
  final bool enabled;
  final Iterable<String>? autofillHints;

  /// So a form can move the caret on from here, which is what Return on a
  /// phone keyboard is expected to do.
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppType.body(13, color: AppColors.inkMuted)),
        const SizedBox(height: 7),
        TextFormField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          maxLines: obscure ? 1 : maxLines,
          validator: validator,
          enabled: enabled,
          autofillHints: autofillHints,
          focusNode: focusNode,
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          style: AppType.body(15, color: AppColors.ink),
          decoration: InputDecoration(hintText: hint, suffixIcon: suffix),
        ),
      ],
    ),
  );
}

/// A field that opens a picker instead of a keyboard.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.placeholder = 'Choose',
    this.icon = Icons.expand_more_rounded,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;
  final String placeholder;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppType.body(13, color: AppColors.inkMuted)),
        const SizedBox(height: 7),
        Material(
          color: AppColors.field,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.outline),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      value ?? placeholder,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body(
                        15,
                        color: value == null
                            ? AppColors.inkFaint
                            : AppColors.ink,
                      ),
                    ),
                  ),
                  Icon(icon, size: 20, color: AppColors.inkMuted),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The main action on a screen. Shows its own spinner while it runs, so no
/// screen has to hold a separate "saving" flag next to the button.
/// The one button a screen is built around: check in, log the session,
/// build the plan.
///
/// Drawn rather than themed. A flat fill on a near-black page reads as a
/// coloured rectangle; the gradient, the hairline along the top edge and the
/// colour cast underneath give it a body, so the eye lands on it before it
/// lands on anything else.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.busy = false,
    this.icon,
    this.colour,
    this.height = 52,
    this.busyLabel,
  });

  final String label;
  final VoidCallback? onTap;
  final bool busy;

  /// Shown beside the spinner while busy ("Submitting…"). Without it the
  /// spinner replaces the label on its own.
  final String? busyLabel;

  /// Only where it carries meaning -- Share, Add, Send. Never on Save,
  /// Log or Sign in, where the word is already the whole message.
  final IconData? icon;

  /// Overrides the brand indigo, for the one or two places where the
  /// action belongs to a state rather than the brand.
  final Color? colour;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;

    final style = FilledButton.styleFrom(
      minimumSize: Size.fromHeight(height),
      backgroundColor: colour,
      disabledBackgroundColor: colour?.withValues(alpha: 0.45),
    );

    // The spinner replaces the label rather than sitting beside it, and
    // the button keeps its height, so nothing reflows mid-save.
    const spinner = SizedBox(
      height: 20,
      width: 20,
      child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
    );
    final child = busy
        ? (busyLabel == null
              ? spinner
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    spinner,
                    const SizedBox(width: 10),
                    Text(busyLabel!),
                  ],
                ))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: PressScale(
        enabled: enabled,
        // Subtle: the ink ripple is doing most of the work. A big squash
        // on a flat button reads as a toy.
        scale: 0.98,
        haptic: HapticFeedback.lightImpact,
        child: FilledButton(
          onPressed: enabled ? onTap : null,
          style: style,
          child: child,
        ),
      ),
    );
  }
}

/// The second action on a screen: share it, open the website, stop the
/// timer. A tinted fill rather than a bare outline, so it still reads as a
/// button on a dark page but never competes with the primary one.
/// A [PrimaryButton] that owns its own busy state.
///
/// The point is the guard: an academy on a slow connection taps "Log for 21
/// athletes", nothing visibly happens for three seconds, and they tap it
/// again. Taking the future here means the button can refuse the second tap
/// rather than every caller having to remember a `_saving` flag.
class BusyButton extends StatefulWidget {
  const BusyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.colour,
    this.enabled = true,
    this.height = 52,
    this.errorMessage,
  });

  final String label;

  /// Awaited. The button stays busy until it completes, whether it
  /// succeeded or threw.
  final Future<void> Function() onPressed;

  /// Shown if [onPressed] throws. The button catches rather than letting
  /// the failure escape unhandled: a coach who taps Save on a dead
  /// connection should get a sentence, not a silent no-op and a line in a
  /// log file they will never read.
  final String? errorMessage;
  final IconData? icon;
  final Color? colour;
  final bool enabled;
  final double height;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPressed();
    } catch (error, stack) {
      debugPrint('${widget.label} failed: $error\n$stack');
      if (mounted) {
        showToast(
          context,
          widget.errorMessage ?? 'That did not go through. Try again.',
          error: true,
        );
      }
    } finally {
      // The screen may have been popped while the request was in flight.
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PrimaryButton(
    label: widget.label,
    icon: widget.icon,
    colour: widget.colour,
    height: widget.height,
    busy: _busy,
    onTap: widget.enabled ? _run : null,
  );
}

class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.colour,
    this.compact = false,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? colour;

  /// Sized to sit inside a list row rather than to span a page.
  final bool compact;

  /// Red text on a red hairline. Never a filled red button: the fill
  /// belongs to the confirm step, not to the thing that opens it.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final fg = destructive ? AppColors.danger : colour;

    return PressScale(
      enabled: onTap != null,
      scale: 0.98,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          side: destructive
              ? BorderSide(color: AppColors.danger.withValues(alpha: 0.40))
              : null,
          minimumSize: compact ? const Size(0, 38) : null,
          padding: compact ? const EdgeInsets.symmetric(horizontal: 14) : null,
          textStyle: compact
              ? GoogleFonts.dmSans(fontSize: 13.5, fontWeight: FontWeight.w600)
              : null,
          shape: compact
              ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: compact ? 15 : 18),
              SizedBox(width: compact ? 6 : 8),
            ],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}

class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 999,
    this.step = 1,
    this.suffix,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int min, max, step;
  final String? suffix;

  void _bump(int by) {
    final next = (value + by).clamp(min, max);
    if (next != value) {
      HapticFeedback.selectionClick();
      onChanged(next);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: AppType.body(14.5, color: AppColors.ink)),
        ),
        // One pill holding both arrows and the number, rather than two
        // round bubbles either side of it. The bubbles read as a game
        // control; this reads as a field.
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.field,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.outline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Bump(
                icon: Icons.remove_rounded,
                onTap: () => _bump(-step),
                enabled: value > min,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 66),
                child: Text(
                  suffix == null ? '$value' : '$value $suffix',
                  textAlign: TextAlign.center,
                  // DM Sans, not Bebas: this is a value you are editing,
                  // not a headline.
                  style: AppType.body(
                    15,
                    weight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
              ),
              _Bump(
                icon: Icons.add_rounded,
                onTap: () => _bump(step),
                enabled: value < max,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// One arrow of a [StepperRow]. Long-press repeats, accelerating a little,
/// so moving 30 to 90 is one gesture rather than twelve taps.
class _Bump extends StatefulWidget {
  const _Bump({required this.icon, required this.onTap, this.enabled = true});

  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;

  @override
  State<_Bump> createState() => _BumpState();
}

class _BumpState extends State<_Bump> {
  Timer? _repeat;

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  void _start() {
    _repeat?.cancel();
    _repeat = Timer.periodic(
      const Duration(milliseconds: 90),
      (_) => widget.onTap(),
    );
  }

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onLongPressStart: widget.enabled ? (_) => _start() : null,
    onLongPressEnd: (_) => _stop(),
    onLongPressCancel: _stop,
    child: IconButton(
      onPressed: widget.enabled ? widget.onTap : null,
      icon: Icon(widget.icon, size: 18),
      visualDensity: VisualDensity.compact,
      color: AppColors.ink,
      disabledColor: AppColors.inkDisabled,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    ),
  );
}

/// A 1-10 effort scale as a snapping slider, with the number and what it
/// means above it.
///
/// Quicker than stepping to 7 one tap at a time, and the meaning is the
/// part people actually calibrate against.
class RpeSlider extends StatelessWidget {
  const RpeSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'How hard was it?',
  });

  final int value;
  final ValueChanged<int> onChanged;
  final String label;

  static const _meanings = {
    1: 'Very easy',
    2: 'Easy',
    3: 'Light',
    4: 'Comfortable',
    5: 'Moderate',
    6: 'Hard but steady',
    7: 'Hard',
    8: 'Very hard',
    9: 'Near maximal',
    10: 'Maximal',
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: AppType.body(15, weight: FontWeight.w600, color: AppColors.ink),
      ),
      const SizedBox(height: 4),
      Text(
        '$value · ${_meanings[value] ?? ''}',
        style: AppType.body(13.5, color: AppColors.inkMuted),
      ),
      Slider(
        value: value.toDouble(),
        min: 1,
        max: 10,
        divisions: 9,
        onChanged: (v) {
          final next = v.round();
          if (next != value) {
            HapticFeedback.selectionClick();
            onChanged(next);
          }
        },
      ),
    ],
  );
}
