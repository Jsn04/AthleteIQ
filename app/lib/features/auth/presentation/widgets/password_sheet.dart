import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/controls.dart';
import '../../../../core/widgets/shake.dart';
import '../../../../core/widgets/ui_kit.dart';

/// Asks for one password in a sheet.
///
/// [verify] returns null when the password is accepted, or the sentence to
/// show under the field when it is not. The sheet closes itself on success
/// and resolves to true, so a caller never has to pop it from outside.
Future<bool> showPasswordSheet(
  BuildContext context, {
  required String title,
  required String helper,
  required Future<String?> Function(String password) verify,
  String label = 'Password',
  String? hint,
}) async {
  final ok = await showAppSheet<bool>(
    context,
    title: title,
    child: PasswordSheetBody(
      helper: helper,
      label: label,
      hint: hint,
      verify: verify,
    ),
  );
  return ok ?? false;
}

class PasswordSheetBody extends StatefulWidget {
  const PasswordSheetBody({
    super.key,
    required this.helper,
    required this.verify,
    this.label = 'Password',
    this.hint,
  });

  final String helper;
  final String label;
  final String? hint;
  final Future<String?> Function(String password) verify;

  @override
  State<PasswordSheetBody> createState() => _PasswordSheetBodyState();
}

class _PasswordSheetBodyState extends State<PasswordSheetBody> {
  final _controller = TextEditingController();
  final _shake = GlobalKey<ShakeState>();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_controller.text.trim().isEmpty) {
      setState(() => _error = 'Enter the password.');
      _shake.currentState?.shake();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final problem = await widget.verify(_controller.text);
    if (!mounted) return;
    if (problem == null) {
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = problem;
    });
    _shake.currentState?.shake();
  }

  @override
  Widget build(BuildContext context) => Shake(
    key: _shake,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.helper, style: AppType.body(14, color: AppColors.inkMuted)),
        const SizedBox(height: 16),
        Text(widget.label, style: AppType.body(13, color: AppColors.inkMuted)),
        const SizedBox(height: 7),
        TextField(
          controller: _controller,
          autofocus: true,
          obscureText: _hidden,
          enableSuggestions: false,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          style: AppType.body(16, color: AppColors.ink),
          decoration: InputDecoration(
            hintText: widget.hint,
            suffixIcon: IconButton(
              tooltip: _hidden ? 'Show password' : 'Hide password',
              icon: Icon(
                _hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 22,
              ),
              onPressed: () => setState(() => _hidden = !_hidden),
            ),
          ),
        ),
        // Inline under the field, not a boxed notice: one line of red is
        // enough to say what to fix.
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _error!,
              style: AppType.body(13, color: AppColors.danger),
            ),
          ),
        const SizedBox(height: 16),
        PrimaryButton(label: 'Continue', busy: _busy, onTap: _submit),
      ],
    ),
  );
}
