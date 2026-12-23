import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// One place for the little confirmations and complaints, so they look the
/// same everywhere.
void showToast(
  BuildContext context,
  String message, {
  bool error = false,
  IconData? icon,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  // A save lands differently from a failure: a firmer tap for "that went
  // through", a light one for "read this".
  error ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
  final colour = error ? AppColors.danger : AppColors.success;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        // An undoable action stays up long enough to actually undo.
        duration: Duration(
          seconds: onAction != null
              ? 6
              : error
              ? 4
              : 2,
        ),
        action: onAction == null
            ? null
            : SnackBarAction(
                label: actionLabel ?? 'Undo',
                textColor: AppColors.primaryDark,
                onPressed: onAction,
              ),
        content: Row(
          children: [
            Icon(
              icon ??
                  (error
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded),
              color: colour,
              size: 19,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: AppType.body(13.5, color: AppColors.ink),
              ),
            ),
          ],
        ),
      ),
    );
}

/// Asks before anything that cannot be taken back.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  minimumSize: const Size(96, 44),
                )
              : FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return answer ?? false;
}
