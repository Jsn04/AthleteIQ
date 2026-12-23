import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/polling.dart';
import '../../../core/ui/kit.dart';
import '../../../core/utils/json.dart';
import '../../auth/application/auth_providers.dart';
import '../../profile/presentation/widgets/athlete_avatar.dart';
import '../../squad/application/squad_providers.dart';
import '../application/messages_providers.dart';
import '../data/messages_repository.dart';
import 'chat_panel.dart';

/// Every athlete gets a row, so the coach can start a conversation and not
/// only answer one. Latest first, then the silent ones by name.
List<Thread> inbox(List<String> names, List<Thread> threads) {
  final known = {for (final t in threads) t.athleteName: t};
  return [
    for (final n in names)
      known[n] ??
          Thread(
            athleteName: n,
            lastText: '',
            lastSender: '',
            lastAt: '',
            unreadCount: 0,
          ),
  ]..sort((a, b) {
    if (a.lastAt.isEmpty && b.lastAt.isEmpty) {
      return a.athleteName.compareTo(b.athleteName);
    }
    return b.lastAt.compareTo(a.lastAt);
  });
}

String _ago(String iso) {
  final at = DateTime.tryParse(iso);
  if (at == null) return '';
  final gap = DateTime.now().difference(at);
  if (gap.inMinutes < 1) return 'now';
  if (gap.inMinutes < 60) return '${gap.inMinutes}m';
  if (gap.inHours < 24) return '${gap.inHours}h';
  return '${gap.inDays}d';
}

/// The coach's conversations.
class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key, this.initialName});

  final String? initialName;

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> with Polling {
  @override
  void initState() {
    super.initState();
    final name = widget.initialName;
    if (name != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(name);
      });
    }
  }

  @override
  Duration get every => const Duration(seconds: 8);

  @override
  void poll() => ref.invalidate(threadsProvider);

  Future<void> _refresh() async {
    ref
      ..invalidate(rosterProvider)
      ..invalidate(threadsProvider);
    await ref.read(threadsProvider.future);
  }

  Future<void> _open(String name) async {
    await showChat(context, name);
    if (mounted) poll();
  }

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(sessionProvider)?.membersWord ?? 'athletes';
    final roster = ref.watch(rosterProvider);
    final threads = ref.watch(threadsProvider);
    final squad = ref.watch(squadProvider);
    final rows = inbox([
      for (final a in squad) '${a['name']}',
    ], threads.value ?? const []);

    return AppPage(
      title: 'Inbox',
      sub: 'Private messages with your $words',
      lazy: true,
      onRefresh: _refresh,
      children: [
        if ((!roster.hasValue && !roster.hasError) || !threads.hasValue)
          for (var i = 0; i < 6; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Shimmer(height: 74, radius: 22),
            )
        else if (rows.isEmpty)
          Empty(
            icon: Icons.forum_outlined,
            title: 'No conversations yet',
            text: 'Once you have $words, you can message each of them here.',
          )
        else
          for (final t in rows) ...[
            _Row(
              t,
              key: ValueKey(t.athleteName),
              athlete: [
                for (final a in squad)
                  if (a['name'] == t.athleteName) a,
              ].firstOrNull,
              onTap: () => _open(t.athleteName),
            ),
            const Gap(10),
          ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(
    this.thread, {
    super.key,
    required this.athlete,
    required this.onTap,
  });

  final Thread thread;
  final Json? athlete;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fresh = thread.unread > 0;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          AthleteAvatar(athlete, name: thread.athleteName, size: 46),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  thread.athleteName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tx(
                    15.5,
                    Tw.ink,
                    weight: fresh ? bold : semibold,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  thread.lastText.isEmpty
                      ? 'Say hello'
                      : '${thread.lastSender == 'coach' ? 'You: ' : ''}${thread.lastText}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tx(
                    13.5,
                    fresh ? Tw.gray300 : Tw.gray500,
                    weight: fresh ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(_ago(thread.lastAt), style: tx(12.5, Tw.gray500)),
              if (fresh)
                Container(
                  margin: const EdgeInsets.only(top: 5),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Tw.indigo600,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '${thread.unread}',
                    semanticsLabel: '${thread.unread} unread',
                    style: tx(12, Colors.white, weight: bold, height: 1.3),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
