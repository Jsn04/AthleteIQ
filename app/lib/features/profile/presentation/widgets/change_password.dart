import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../auth/application/auth_providers.dart';
import '../../application/profile_providers.dart';

/// The current password, then the new one twice.
Future<void> showChangePassword(BuildContext context) async {
  final changed = await showSheet<bool>(
    context,
    builder: (_) => const _ChangePassword(),
  );
  if (changed == true && context.mounted) {
    await say(
      context,
      'Password changed. Use the new one next time you sign in.',
    );
  }
}

class _ChangePassword extends ConsumerStatefulWidget {
  const _ChangePassword();

  @override
  ConsumerState<_ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends ConsumerState<_ChangePassword> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;

  /// Which box is wrong, and why.
  (TextEditingController, String)? _wrong;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in [_current, _next, _again]) {
      c.addListener(_typed);
    }
  }

  @override
  void dispose() {
    for (final c in [_current, _next, _again]) {
      c.dispose();
    }
    super.dispose();
  }

  void _typed() {
    if (_wrong != null || _error != null) {
      setState(() => _wrong = _error = null);
    }
  }

  (TextEditingController, String)? _check() {
    final next = _next.text.trim();
    if (_current.text.trim().isEmpty) {
      return (_current, 'Enter your current password.');
    }
    if (next == _current.text.trim()) {
      return (_next, "Choose a password you aren't using already.");
    }
    if (next.length < 8) return (_next, 'At least 8 characters.');
    if (_next.text != _again.text) {
      return (_again, 'The two passwords are different.');
    }
    return null;
  }

  Future<void> _save() async {
    final me = ref.read(sessionProvider);
    if (me == null || _busy) return;
    final wrong = _check();
    if (wrong != null) {
      HapticFeedback.heavyImpact();
      setState(() => _wrong = wrong);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .changePassword(
            me.academyId,
            me.athleteName,
            current: _current.text.trim(),
            next: _next.text.trim(),
          );
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (e.statusCode == 403) {
          _wrong = (_current, e.message);
        } else if (e.isRateLimited) {
          _error = 'Too many tries. Wait a minute and try again.';
        } else {
          _error = e.message;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final coach = ref.watch(sessionProvider)?.staffWord ?? 'coach';
    String? wrong(TextEditingController c) =>
        _wrong?.$1 == c ? _wrong!.$2 : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          'Change password',
          sub: "Never changed it? It's the one your $coach gave you.",
        ),
        PasswordInput(
          controller: _current,
          label: 'Current password',
          autofill: const [AutofillHints.password],
          error: wrong(_current),
        ),
        const SizedBox(height: 18),
        PasswordInput(
          controller: _next,
          label: 'New password',
          hint: 'At least 8 characters',
          autofill: const [AutofillHints.newPassword],
          error: wrong(_next),
        ),
        const SizedBox(height: 18),
        PasswordInput(
          controller: _again,
          label: 'Type the new one again',
          autofill: const [AutofillHints.newPassword],
          error: wrong(_again),
          onSubmitted: (_) => _save(),
        ),
        if (_error != null) ...[const SizedBox(height: 14), FormError(_error!)],
        const SizedBox(height: 22),
        AppButton(
          _busy ? 'Saving' : 'Save new password',
          onTap: _save,
          busy: _busy,
          fill: Tw.indigo600,
          wide: true,
        ),
      ],
    );
  }
}
