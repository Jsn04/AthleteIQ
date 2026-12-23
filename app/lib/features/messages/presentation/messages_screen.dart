import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/web/nav.dart';
import '../../../core/web/polling.dart';
import '../../../core/web/web_form.dart';
import '../../../core/web/web_kit.dart';
import '../../auth/application/auth_providers.dart';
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

/// The coach's conversations: `/messages` on the website.
class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> with Polling {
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

    return WebPage(
      lazy: true,
      onRefresh: _refresh,
      children: [
        Column(
          key: const ValueKey('header'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RisingTitle(
              'Messages',
              style: tx(24, Colors.white, weight: black, tracking: tight),
            ),
            const SizedBox(height: 4),
            Text('Direct messages with your $words', style: tx(14, Tw.gray500)),
            const SizedBox(height: 16),
            QuietButton('← Dashboard', onTap: () => goHome(context)),
          ],
        ),
        const Gap(32),
        if ((!roster.hasValue && !roster.hasError) || !threads.hasValue)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 80),
            child: Center(child: Spinner()),
          )
        else if (rows.isEmpty)
          WebCard(
            padding: const EdgeInsets.all(48),
            child: Column(
              children: [
                Text(
                  'No conversations yet',
                  style: tx(16, Tw.gray400, weight: bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Messages from $words will show up here.',
                  textAlign: TextAlign.center,
                  style: tx(14, Tw.gray500),
                ),
              ],
            ),
          )
        else
          for (final t in rows) ...[
            _Row(
              t,
              key: ValueKey(t.athleteName),
              onTap: () => _open(t.athleteName),
            ),
            const Gap(8),
          ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.thread, {super.key, required this.onTap});

  final Thread thread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => WebCard(
    padding: const EdgeInsets.all(16),
    onTap: onTap,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      thread.athleteName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tx(14, Colors.white, weight: black),
                    ),
                  ),
                  if (thread.unread > 0)
                    Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Tw.purple600,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${thread.unread}',
                        semanticsLabel: '${thread.unread} unread',
                        style: tx(10, Colors.white, weight: black),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                thread.lastText.isEmpty
                    ? 'No messages yet · tap to start'
                    : '${thread.lastSender == 'coach' ? 'You: ' : ''}${thread.lastText}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tx(12, Tw.gray500, italic: thread.lastText.isEmpty),
              ),
            ],
          ),
        ),
        if (thread.lastAt.isNotEmpty) ...[
          const SizedBox(width: 12),
          Text(
            _ago(thread.lastAt).toUpperCase(),
            style: tx(10, Tw.gray500, weight: bold),
          ),
        ],
      ],
    ),
  );
}
