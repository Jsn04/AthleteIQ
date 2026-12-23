import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/sport_style.dart';
import '../../../../core/constants/sports.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/live_motion.dart';
import '../../../../core/ui/nav.dart';
import '../../../auth/application/auth_providers.dart';
import '../../application/squad_providers.dart';

Future<void> showAddAthlete(BuildContext context, WidgetRef ref) async {
  if (!requireAccess(ref)) return;
  await showSheet<void>(context, builder: (_) => const _AddAthlete());
}

class _AddAthlete extends ConsumerStatefulWidget {
  const _AddAthlete();

  @override
  ConsumerState<_AddAthlete> createState() => _AddAthleteState();
}

class _AddAthleteState extends ConsumerState<_AddAthlete> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _goals = <String>{};
  String _sport = '';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final me = ref.read(sessionProvider);
    if (me == null || _busy) return;
    final name = _name.text.trim();
    final sport = me.isGym
        ? _goals.join(', ')
        : me.coachSport.isEmpty
        ? _sport
        : me.coachSport;
    if (name.isEmpty || sport.isEmpty) {
      setState(
        () => _error = name.isEmpty
            ? 'Enter their full name.'
            : me.isGym
            ? 'Pick at least one goal.'
            : 'Pick their sport.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(squadRepositoryProvider)
          .add(
            me.academyId,
            name: name,
            sport: sport,
            age: int.tryParse(_age.text.trim()),
          );
      ref.invalidate(rosterProvider);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          me.isGym ? 'Add a member' : 'Add an athlete',
          sub: 'They can fill in the rest of their profile themselves.',
        ),
        AppInput(
          controller: _name,
          label: 'Full name',
          hint: 'First and last name',
          capitals: TextCapitalization.words,
          action: TextInputAction.next,
        ),
        const SizedBox(height: 16),
        AppInput(
          controller: _age,
          label: 'Age',
          hint: 'Leave blank if you are not sure',
          keyboard: TextInputType.number,
          maxLength: 2,
        ),
        const SizedBox(height: 16),
        if (me.isGym)
          Named(
            'Goals',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in gymGoals)
                  Choice(
                    g,
                    on: _goals.contains(g),
                    onTap: () => setState(
                      () =>
                          _goals.contains(g) ? _goals.remove(g) : _goals.add(g),
                    ),
                  ),
              ],
            ),
          )
        else if (me.coachSport.isEmpty)
          Named(
            'Sport',
            child: GlidePills(
              options: kSports,
              icons: [for (final s in kSports) styleForSport(s).icon],
              picked: kSports.indexOf(_sport),
              onPick: (i) => setState(() => _sport = kSports[i]),
            ),
          ),
        if (_error != null) ...[const SizedBox(height: 16), FormError(_error!)],
        const SizedBox(height: 22),
        AppButton(
          _busy ? 'Adding' : 'Add to ${me.isGym ? 'gym' : 'squad'}',
          onTap: _add,
          busy: _busy,
          fill: Tw.indigo600,
          wide: true,
        ),
      ],
    );
  }
}
