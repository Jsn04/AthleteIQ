import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_config.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/utils/whatsapp.dart';
import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../athlete/application/athlete_providers.dart';
import '../../../athlete/presentation/widgets/athlete_cards.dart';
import '../../../auth/application/auth_providers.dart';
import '../../../profile/presentation/widgets/athlete_avatar.dart';
import '../../application/squad_providers.dart';

/// A WhatsApp to each parent, written from today's insight. The coach still
/// presses send in WhatsApp itself.
Future<void> showBroadcast(BuildContext context) => showSheet<void>(
  context,
  padding: EdgeInsets.zero,
  scrolls: false,
  builder: (_) => const _Broadcast(),
);

String updateMessage(String academy, String name, String? note) {
  final first = Fmt.firstName(name);
  return '👋 Hello from *$academy*\n\n'
      "Here's a quick update on *$name* from today's session:\n\n"
      '${note == null ? '' : '📊 *Performance Note:*\n$note\n\n'}'
      '✅ $first has been monitored today using AthleteIQ — our performance tracking system.\n\n'
      "If you have any questions about $first's training, feel free to reach out directly.\n\n"
      '— Coach, $academy';
}

String recoveryMessage(String academy, String name, Json advice) {
  final note = Fmt.prose(advice['coach_message']);
  final moves = rowsOf(advice['exercises']);
  final out = StringBuffer('🚨 *Recovery Alert — $name*\n$academy\n\n');
  if (note.isNotEmpty) out.write("*Coach's Note:*\n$note\n\n");
  if (moves.isNotEmpty) {
    out.write('*Home Recovery Exercises:*\n');
    for (final (i, m) in moves.indexed) {
      out.write('${i + 1}. *${m['name']}* (${m['duration']})\n');
      final how = Fmt.prose(m['how']);
      if (how.isNotEmpty) out.write('   $how\n');
    }
  }
  out.write(
    '\n🔗 View detailed stats: ${AppConfig.siteUrl}/login\n— AthleteIQ',
  );
  return '$out';
}

class _Broadcast extends ConsumerStatefulWidget {
  const _Broadcast();

  @override
  ConsumerState<_Broadcast> createState() => _BroadcastState();
}

class _BroadcastState extends ConsumerState<_Broadcast> {
  /// Who has been sent to today, kept on the phone and forgotten tomorrow.
  static const _sentKey = 'broadcast_sent';
  static const _alertKey = 'recovery_sent';

  Set<String> _sent = {};
  Set<String> _alerted = {};
  final _loading = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Set<String>> _stored(SharedPreferences p, String key) async {
    final rows = p.getStringList(key) ?? const [];
    if (rows.isEmpty || rows.first != todayIso()) return {};
    return rows.skip(1).toSet();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final sent = await _stored(p, _sentKey);
    final alerted = await _stored(p, _alertKey);
    if (!mounted) return;
    setState(() {
      _sent = sent;
      _alerted = alerted;
    });
  }

  Future<void> _remember(String key, Set<String> names) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(key, [todayIso(), ...names]);
  }

  String get _academy {
    final name = ref.read(sessionProvider)?.academyName ?? '';
    return name.isEmpty ? 'Academy' : name;
  }

  String? _note(Json? insight) =>
      said(insight?['insight']) ?? said(insight?['athlete_message']);

  Future<void> _send(String name, Object? phone) async {
    final insight = ref.read(insightProvider(name)).value;
    await openWhatsApp(
      updateMessage(_academy, name, _note(insight)),
      phone: phone,
    );
    if (!mounted) return;
    setState(() => _sent = {..._sent, name});
    await _remember(_sentKey, _sent);
  }

  Future<void> _sendRecovery(String name, Object? phone) async {
    final me = ref.read(sessionProvider);
    if (me == null) return;
    if (_alerted.contains(name)) {
      return say(
        context,
        "Recovery message already sent to ${Fmt.firstName(name)}'s parent today.",
      );
    }
    setState(() => _loading.add(name));
    try {
      final advice = await ref
          .read(athleteRepositoryProvider)
          .parentView(me.academyId, name);
      await openWhatsApp(recoveryMessage(_academy, name, advice), phone: phone);
      _alerted = {..._alerted, name};
      await _remember(_alertKey, _alerted);
    } catch (_) {
      if (mounted) {
        await say(
          context,
          "Couldn't write the recovery message. Check your connection and try again.",
        );
      }
    }
    if (mounted) setState(() => _loading.remove(name));
  }

  @override
  Widget build(BuildContext context) {
    final squad = ref.watch(squadProvider);
    final checkins = ref.watch(checkinsProvider);
    // Whoever can be written to today comes first.
    final here = [
      for (final a in squad)
        if (checkins.containsKey(norm(a['name']))) a,
    ];
    final away = [
      for (final a in squad)
        if (!checkins.containsKey(norm(a['name']))) a,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 14, 0),
          child: SheetHeader(
            'Message parents',
            sub:
                '${here.length} of ${squad.length} checked in today. You press send in WhatsApp yourself.',
          ),
        ),
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            itemCount: squad.length,
            separatorBuilder: (_, _) => Divider(height: 1, color: Tw.gray700),
            itemBuilder: (_, i) => i < here.length
                ? _row(here[i], true)
                : _row(away[i - here.length], false),
          ),
        ),
      ],
    );
  }

  Widget _row(Json athlete, bool here) {
    final name = '${athlete['name'] ?? ''}';
    final phone = athlete['parent_phone'];
    final level = ref.watch(verdictProvider(name));
    final note = _note(ref.watch(insightProvider(name)).value);
    final busy = _loading.contains(name);
    final reachable = whatsAppNumber(phone).isNotEmpty;
    final sent = _sent.contains(name);

    return Opacity(
      opacity: here && reachable ? 1 : .6,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AthleteAvatar(athlete, size: 44),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tx(15.5, Tw.ink, weight: semibold),
                      ),
                      Text(
                        !reachable
                            ? 'No parent number on file'
                            : !here
                            ? 'No check-in today'
                            : note ?? 'No insight yet today',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tx(13, Tw.gray500, height: 1.4),
                      ),
                    ],
                  ),
                ),
                if (here && reachable) ...[
                  const SizedBox(width: 10),
                  sent
                      ? Tag(
                          'Sent',
                          colour: Tw.emerald400,
                          icon: Icons.check_rounded,
                        )
                      : AppButton(
                          'Send',
                          icon: Icons.send_rounded,
                          onTap: () => _send(name, phone),
                          fill: Tw.green600,
                        ),
                ],
              ],
            ),
            if (here && reachable && level == 'red')
              Padding(
                padding: const EdgeInsets.only(left: 57, top: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AppButton(
                    _alerted.contains(name)
                        ? 'Recovery advice sent'
                        : 'Send recovery advice',
                    icon: Icons.healing_rounded,
                    onTap: busy ? null : () => _sendRecovery(name, phone),
                    busy: busy,
                    fill: Tw.rose500.withValues(alpha: .14),
                    colour: Tw.rose400,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
