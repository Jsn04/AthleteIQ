import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../auth/application/auth_providers.dart';
import '../../application/profile_providers.dart';

/// The current password, then the new one twice. For whoever is signed in, or
/// for the coach of one [sport] when the head coach gives them a password.
Future<void> showChangePassword(BuildContext context, {String? sport}) async {
  final changed = await showSheet<bool>(
    context,
    builder: (_) => _ChangePassword(sport),
  );
  if (changed == true && context.mounted) {
    await say(
      context,
      sport == null
          ? 'Password changed. Use the new one next time you sign in.'
          : '$sport coach password saved. Give it to them yourself.',
    );
  }
}

/// The head coach picks which sport's coach gets a new password.
Future<void> showSportPasswords(
  BuildContext context,
  List<String> sports,
) async {
  final sport = await showSheet<String>(
    context,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHeader(
          'Sport coaches',
          sub: 'Give a coach their own password. They only see their sport.',
        ),
        Group(
          children: [
            for (final s in sports)
              RowTile(
                '$s coach',
                icon: Icons.sports_rounded,
                onTap: () => Navigator.of(context).pop(s),
              ),
          ],
        ),
      ],
    ),
  );
  if (sport != null && context.mounted) {
    await showChangePassword(context, sport: sport);
  }
}

/// On a coach's home until they choose a password of their own.
class FirstPasswordCard extends ConsumerWidget {
  const FirstPasswordCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(sessionProvider)?.firstPassword ?? false)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        onTap: () => showChangePassword(context),
        child: Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: Tw.amber400, size: 26),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Choose your own password',
                    style: tx(16, Tw.ink, weight: bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "You're still using the first one, which is the same for every new academy.",
                    style: tx(14, Tw.gray400, height: 1.4),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Tw.gray600),
          ],
        ),
      ),
    );
  }
}

class _ChangePassword extends ConsumerStatefulWidget {
  const _ChangePassword(this.sport);

  /// Another coach's sport, or null for one's own password.
  final String? sport;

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
      final current = _current.text.trim(), next = _next.text.trim();
      if (me.isCoach) {
        await ref
            .read(authRepositoryProvider)
            .changeCoachPassword(
              me.academyId,
              current: current,
              next: next,
              sport: widget.sport ?? me.coachSport,
            );
        if (widget.sport == null) {
          await ref.read(sessionProvider.notifier).choseOwnPassword();
        }
      } else {
        await ref
            .read(profileRepositoryProvider)
            .changePassword(
              me.academyId,
              me.athleteName,
              current: current,
              next: next,
            );
      }
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (e.statusCode == 403) {
          _wrong = (_current, e.message);
        } else if (e.statusCode == 422) {
          _wrong = (_next, e.message);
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
    final me = ref.watch(sessionProvider);
    final coach = me?.staffWord ?? 'coach';
    final member = me?.membersWord ?? 'athletes';
    final sport = widget.sport;
    // Changing the head coach's shuts the ready-made ones for each sport.
    final shuts =
        sport == null &&
        (me?.isCoach ?? false) &&
        me!.coachSport.isEmpty &&
        me.firstPassword &&
        !me.isGym;
    String? wrong(TextEditingController c) =>
        _wrong?.$1 == c ? _wrong!.$2 : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          sport == null ? 'Change password' : '$sport coach',
          sub: me?.isCoach ?? false
              ? "Only for ${me!.isGym ? 'trainers' : 'coaches'}, so keep it from your $member. It isn't the academy's password."
              : "Never changed it? It's the one your $coach gave you.",
        ),
        PasswordInput(
          controller: _current,
          label: sport == null ? 'Current password' : 'Your own password',
          autofill: const [AutofillHints.password],
          error: wrong(_current),
        ),
        const SizedBox(height: 18),
        PasswordInput(
          controller: _next,
          label: sport == null ? 'New password' : 'Their new password',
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
        if (shuts) ...[
          const SizedBox(height: 14),
          Text(
            'This also switches off the first passwords for coaches of one sport. You can give each of them a new one from Account.',
            style: tx(14, Tw.gray400, height: 1.5),
          ),
        ],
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
