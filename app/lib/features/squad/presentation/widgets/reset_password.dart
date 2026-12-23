import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/utils/format.dart';
import '../../../auth/application/auth_providers.dart';
import '../../../profile/application/profile_providers.dart';

/// Gives an athlete who forgot theirs a temporary password, shown this once.
Future<void> showResetPassword(BuildContext context, String name, Object id) =>
    showSheet<void>(
      context,
      builder: (_) => _Reset(name: name, id: id),
    );

class _Reset extends ConsumerStatefulWidget {
  const _Reset({required this.name, required this.id});

  final String name;
  final Object id;

  @override
  ConsumerState<_Reset> createState() => _ResetState();
}

class _ResetState extends ConsumerState<_Reset> {
  final _academy = TextEditingController();
  bool _busy = false;
  bool _copied = false;
  String? _wrong;
  String? _error;
  String? _given;

  @override
  void initState() {
    super.initState();
    _academy.addListener(() {
      if (_wrong != null || _error != null) {
        setState(() => _wrong = _error = null);
      }
    });
  }

  @override
  void dispose() {
    _academy.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    final me = ref.read(sessionProvider);
    if (me == null || _busy) return;
    if (_academy.text.isEmpty) {
      setState(() => _wrong = "Enter your academy's password.");
      return;
    }
    setState(() => _busy = true);
    try {
      final given = await ref
          .read(profileRepositoryProvider)
          .resetPassword(me.academyId, widget.id, _academy.text);
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => _given = given);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.statusCode == 403) {
          _wrong = e.message;
        } else {
          _error = e.isRateLimited
              ? 'Too many tries. Wait a minute and try again.'
              : e.message;
        }
      });
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final first = Fmt.firstName(widget.name);
    final given = _given;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: given == null
          ? [
              SheetHeader(
                'Reset password',
                sub: "$first gets a new one, and the old one stops working.",
              ),
              PasswordInput(
                controller: _academy,
                label: "Your academy's password",
                hint: 'The one used to sign in to the academy',
                error: _wrong,
                onSubmitted: (_) => _reset(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                FormError(_error!),
              ],
              const SizedBox(height: 22),
              AppButton(
                _busy ? 'Resetting' : 'Give a new password',
                onTap: _reset,
                busy: _busy,
                fill: Tw.indigo600,
                wide: true,
              ),
            ]
          : [
              SheetHeader("$first's temporary password"),
              AppCard(
                colour: Tw.gray850,
                child: Center(
                  child: SelectableText(
                    given,
                    style: tx(27, Tw.ink, weight: bold, tracking: .04),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                "Give it to $first now, as it won't be shown again. They sign in with their full name and this, then change it under Profile.",
                style: tx(15, Tw.gray400, height: 1.5),
              ),
              const SizedBox(height: 22),
              AppButton(
                _copied ? 'Copied' : 'Copy',
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: given));
                  if (mounted) setState(() => _copied = true);
                },
                fill: Tw.indigo600,
                wide: true,
              ),
              const SizedBox(height: 10),
              AppButton(
                'Done',
                onTap: () => Navigator.of(context).pop(),
                colour: Tw.gray400,
                wide: true,
              ),
            ],
    );
  }
}
