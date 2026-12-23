import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../squad/application/squad_providers.dart';
import '../../squad/data/squad_member.dart';
import '../../../core/widgets/loader.dart';

/// Parent broadcast, the same job the website does from the dashboard.
///
/// Nothing is sent from the app: each tap opens WhatsApp with the message
/// already written, and the coach presses send. That is deliberate. The
/// message goes from the coach's own number, so a parent replying reaches a
/// person, and no athlete's health note leaves the phone through a server we
/// would then have to be trusted with.
///
/// Only athletes who checked in today appear as sendable — a parent update
/// with nothing behind it is worse than no update.
class BroadcastScreen extends ConsumerStatefulWidget {
  const BroadcastScreen({super.key});

  @override
  ConsumerState<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends ConsumerState<BroadcastScreen> {
  Set<String> _sent = {};
  Set<String> _recoverySent = {};
  String? _busy;

  String get _key => 'broadcast_sent_${todayIso()}';
  String get _recoveryKey => 'recovery_sent_${todayIso()}';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _sent = (prefs.getStringList(_key) ?? const []).toSet();
      _recoverySent = (prefs.getStringList(_recoveryKey) ?? const []).toSet();
    });
  }

  Future<void> _remember(String key, Set<String> value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, value.toList());
  }

  Future<void> _open(String phone, String message, String name) async {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final uri = Uri.parse(
      'https://wa.me/91$digits?text=${Uri.encodeComponent(message)}',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) {
      if (mounted) {
        showToast(context, 'Could not open WhatsApp.', error: true);
      }
      return;
    }
    setState(() => _sent = {..._sent, name});
    await _remember(_key, _sent);
  }

  String _update(SquadMember m, String academyName) {
    final first = Fmt.firstName(m.name);
    final note = m.verdict.trim();
    final buffer = StringBuffer()
      ..writeln('Hello from *$academyName*')
      ..writeln()
      ..writeln("Here's a quick update on *${m.name}* from today's session:")
      ..writeln();
    if (note.isNotEmpty && note.toLowerCase() != 'no data yet') {
      buffer
        ..writeln('*Performance note:*')
        ..writeln(note)
        ..writeln();
    }
    buffer
      ..writeln(
        '$first was monitored today with AthleteIQ, our performance '
        'tracking system.',
      )
      ..writeln()
      ..writeln(
        "If you have any questions about $first's training, just reply here.",
      )
      ..writeln()
      ..write('— Coach, $academyName');
    return buffer.toString();
  }

  Future<void> _sendRecovery(SquadMember m, String academyName) async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    if (_recoverySent.contains(m.name)) {
      showToast(
        context,
        "${Fmt.firstName(m.name)}'s parent already had a recovery note today.",
      );
      return;
    }
    setState(() => _busy = m.name);
    try {
      final data = await ref
          .read(apiProvider)
          .get(
            '/ai/parent-recovery/${Uri.encodeComponent(m.name)}',
            query: {'academy_id': session.academyId},
          );
      final buffer = StringBuffer()
        ..writeln('*Recovery note — ${m.name}*')
        ..writeln(academyName)
        ..writeln();
      if (data is Map) {
        final coach = (data['coach_message'] ?? '').toString().trim();
        if (coach.isNotEmpty) {
          buffer
            ..writeln("*Coach's note:*")
            ..writeln(coach)
            ..writeln();
        }
        final exercises = data['exercises'];
        if (exercises is List && exercises.isNotEmpty) {
          buffer.writeln('*At home:*');
          for (var i = 0; i < exercises.length; i++) {
            final e = exercises[i];
            if (e is! Map) continue;
            buffer.writeln('${i + 1}. *${e['name']}* (${e['duration'] ?? ''})');
            final how = (e['how'] ?? '').toString().trim();
            if (how.isNotEmpty) buffer.writeln('   $how');
          }
          buffer.writeln();
        }
      }
      buffer.write('— AthleteIQ');

      await _open(m.parentPhone, buffer.toString(), m.name);
      setState(() => _recoverySent = {..._recoverySent, m.name});
      await _remember(_recoveryKey, _recoverySent);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final squad = ref.watch(squadProvider).value ?? const <SquadMember>[];
    final academyName = session?.academyName ?? 'Academy';
    final checkedIn = squad.where((m) => m.checkedInToday).length;
    final reachable = squad.where((m) => m.parentPhone.isNotEmpty).length;

    return AppScaffold(
      header: const AppHeader(
        title: 'Parent update',
        eyebrow: 'Broadcast',
        back: true,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
        children: [
          AppSurface(
            child: Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Checked in',
                    value: '$checkedIn',
                    note: 'of ${squad.length}',
                  ),
                ),
                Container(width: 1, height: 42, color: AppColors.hairline),
                Expanded(
                  child: StatTile(
                    label: 'Have a number',
                    value: '$reachable',
                    note: 'parents on file',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          NoticeBox(
            icon: Icons.chat_rounded,
            color: AppColors.primary,
            message:
                'Each tap opens WhatsApp with the message written. You press '
                'send, so it comes from your number and a parent can reply to '
                'you. Sent marks clear at midnight.',
          ),
          const SectionTitle('Squad'),
          if (squad.isEmpty)
            const EmptyState(
              icon: Icons.group_rounded,
              title: 'Nobody on the roster',
              message: 'Add athletes before sending anything to parents.',
            )
          else
            for (var i = 0; i < squad.length; i++)
              FadeSlideIn(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Row(
                    member: squad[i],
                    sent: _sent.contains(squad[i].name),
                    recoverySent: _recoverySent.contains(squad[i].name),
                    busy: _busy == squad[i].name,
                    onOpenProfile: () =>
                        context.push(AppRoutes.athlete(squad[i].name)),
                    onSend: () => _open(
                      squad[i].parentPhone,
                      _update(squad[i], academyName),
                      squad[i].name,
                    ),
                    onRecovery: () => _sendRecovery(squad[i], academyName),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.member,
    required this.sent,
    required this.recoverySent,
    required this.busy,
    required this.onOpenProfile,
    required this.onSend,
    required this.onRecovery,
  });

  final SquadMember member;
  final bool sent;
  final bool recoverySent;
  final bool busy;
  final VoidCallback onOpenProfile;
  final VoidCallback onSend;
  final VoidCallback onRecovery;

  @override
  Widget build(BuildContext context) {
    final noPhone = member.parentPhone.isEmpty;
    final atRisk = riskRank(member.riskLevel) == 0;

    final String note;
    if (noPhone) {
      note = 'No parent number on file';
    } else if (!member.checkedInToday) {
      note = 'No check-in today';
    } else if (member.verdict.trim().isEmpty) {
      note = 'Checked in — no note from the AI yet';
    } else {
      note = member.verdict.trim();
    }

    return AppSurface(
      radius: 18,
      shadow: false,
      onTap: onOpenProfile,
      padding: const EdgeInsets.fromLTRB(15, 13, 13, 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body(
                    15,
                    weight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body(
                    12.5,
                    color: noPhone || !member.checkedInToday
                        ? AppColors.inkFaint
                        : AppColors.forRisk(member.riskLevel),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (busy)
            const BoltLoader(size: 22)
          else if (noPhone)
            SoftPill(label: 'No number')
          else if (!member.checkedInToday)
            SoftPill(label: 'Skipped')
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (sent)
                  SoftPill(label: 'Sent', color: AppColors.success, dot: true)
                else
                  GhostButton(
                    label: 'Send',
                    icon: Icons.send_rounded,
                    compact: true,
                    colour: AppColors.success,
                    onTap: onSend,
                  ),
                if (atRisk && !recoverySent) ...[
                  const SizedBox(height: 7),
                  GhostButton(
                    label: 'Recovery',
                    icon: Icons.healing_rounded,
                    compact: true,
                    colour: AppColors.danger,
                    onTap: onRecovery,
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
