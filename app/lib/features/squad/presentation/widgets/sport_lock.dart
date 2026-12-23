import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/widgets/shake.dart';
import '../../../auth/application/auth_providers.dart';
import '../../application/squad_providers.dart';

/// A sport's name over its athletes, with how many have checked in.
class SportHeading extends ConsumerWidget {
  const SportHeading(this.sport, this.people, {super.key});

  final String sport;
  final List<Json> people;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checkins = ref.watch(checkinsProvider);
    final mine = ref.watch(
      sessionProvider.select((s) => s?.coachSport.isNotEmpty ?? false),
    );
    final open =
        !mine && ref.watch(unlockedSportsProvider).contains(norm(sport));
    final active = people
        .where((a) => checkins.containsKey(norm(a['name'])))
        .length;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  sport,
                  style: tx(
                    18,
                    Tw.ink,
                    weight: bold,
                    tracking: -.02,
                    height: 1.3,
                  ),
                ),
              ),
              Text(
                '$active of ${people.length} checked in',
                style: tx(13, Tw.gray500),
              ),
            ],
          ),
        ),
        if (open) ...[
          RoundIcon(
            Icons.lock_open_rounded,
            label: 'Lock $sport',
            size: 36,
            onTap: () => ref.read(unlockedSportsProvider.notifier).lock(sport),
          ),
          RoundIcon(
            Icons.open_in_full_rounded,
            label: 'Open $sport',
            size: 36,
            onTap: () => context.push(AppRoutes.sport(sport)),
          ),
        ],
      ],
    );
  }
}

/// An admin opens each sport by typing its name.
class LockedSport extends StatelessWidget {
  const LockedSport(this.sport, {super.key});

  final String sport;

  @override
  Widget build(BuildContext context) => Group(
    children: [
      RowTile(
        '$sport is locked',
        icon: Icons.lock_rounded,
        sub: 'Open it to see scores and check-ins',
        onTap: () => showSheet<void>(context, builder: (_) => _Unlock(sport)),
      ),
    ],
  );
}

class _Unlock extends ConsumerStatefulWidget {
  const _Unlock(this.sport);

  final String sport;

  @override
  ConsumerState<_Unlock> createState() => _UnlockState();
}

class _UnlockState extends ConsumerState<_Unlock> {
  final _text = TextEditingController();
  final _shake = GlobalKey<ShakeState>();
  bool _wrong = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _unlock() {
    if (norm(_text.text) != norm(widget.sport)) {
      setState(() => _wrong = true);
      _shake.currentState?.shake();
      return;
    }
    ref.read(unlockedSportsProvider.notifier).open(widget.sport);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHeader(
        'Unlock ${widget.sport}',
        sub: 'Type the name of the sport to open it.',
      ),
      Shake(
        key: _shake,
        child: AppInput(
          controller: _text,
          hint: widget.sport,
          autofocus: true,
          capitals: TextCapitalization.words,
          error: _wrong ? "That isn't it. Try again." : null,
          onChanged: (_) {
            if (_wrong) setState(() => _wrong = false);
          },
          onSubmitted: (_) => _unlock(),
        ),
      ),
      const SizedBox(height: 18),
      AppButton('Unlock', onTap: _unlock, fill: Tw.indigo600, wide: true),
    ],
  );
}
