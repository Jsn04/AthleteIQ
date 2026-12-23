import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/web/polling.dart';
import '../../../core/web/web_kit.dart';
import '../../../core/widgets/motion.dart' show stillness;
import '../../auth/application/auth_providers.dart';
import '../application/messages_providers.dart';
import '../data/messages_repository.dart';

/// One conversation, in a panel over the page it was opened from.
Future<void> showChat(BuildContext context, String athleteName) =>
    showWebModal<void>(
      context,
      colour: Tw.gray900,
      padding: EdgeInsets.zero,
      scrolls: false,
      builder: (_) => ChatPanel(athleteName: athleteName),
    );

class ChatPanel extends ConsumerStatefulWidget {
  const ChatPanel({super.key, required this.athleteName});

  final String athleteName;

  @override
  ConsumerState<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends ConsumerState<ChatPanel> with Polling {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  bool _failed = false;
  int _shown = 0;

  @override
  Duration get every => const Duration(seconds: 4);

  @override
  void poll() => ref.invalidate(threadProvider(widget.athleteName));

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// A new message on screen is a message read, and is worth scrolling to.
  void _arrived(List<Message> all) {
    if (all.length == _shown) return;
    final first = _shown == 0;
    _shown = all.length;
    final me = ref.read(sessionProvider);
    if (me != null) {
      ref
          .read(messagesRepositoryProvider)
          .markRead(me.academyId, widget.athleteName, reader: me.role)
          .then((_) {
            if (mounted && me.isCoach) ref.invalidate(threadsProvider);
          })
          .catchError((_) {});
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      first || stillness(context)
          ? _scroll.jumpTo(end)
          : _scroll.animateTo(
              end,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
    });
  }

  Future<void> _send() async {
    final me = ref.read(sessionProvider);
    final body = _text.text.trim();
    if (body.isEmpty || _sending || me == null) return;
    setState(() {
      _sending = true;
      _failed = false;
    });
    _text.clear();
    try {
      await ref
          .read(messagesRepositoryProvider)
          .send(
            academyId: me.academyId,
            athleteName: widget.athleteName,
            sender: me.role,
            text: body,
          );
      poll();
    } catch (_) {
      if (!mounted) return;
      _text.text = body;
      _failed = true;
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    final thread = ref.watch(threadProvider(widget.athleteName));
    final all = thread.value ?? const <Message>[];
    if (thread.hasValue) _arrived(all);

    return SizedBox(
      height: 600,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Tw.gray700)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        me?.isCoach ?? false
                            ? widget.athleteName
                            : me?.isGym ?? false
                            ? 'Trainer'
                            : 'Coach',
                        style: tx(14, Colors.white, weight: black),
                      ),
                      const Label('Messages', weight: bold),
                    ],
                  ),
                ),
                CloseX(onTap: () => Navigator.of(context).pop()),
              ],
            ),
          ),
          Expanded(
            child: all.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Text(
                        thread.isLoading && !thread.hasValue
                            ? 'Loading...'
                            : 'No messages yet. Say hello.',
                        style: tx(12, Tw.gray500),
                      ),
                    ),
                  )
                : ListView.separated(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: all.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) =>
                        _Line(all[i], mine: all[i].sender == me?.role),
                  ),
          ),
          if (_failed)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Message failed to send. Try again.',
                  style: tx(12, Tw.rose400),
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Tw.gray700)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: WebInput(
                    controller: _text,
                    hint: 'Type a message...',
                    fill: Tw.gray800,
                    focus: Tw.purple500,
                    capitals: TextCapitalization.sentences,
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                WebButton(
                  'Send',
                  onTap: _text.text.trim().isEmpty || _sending ? null : _send,
                  fill: Tw.purple600,
                  size: 14,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.message, {required this.mine});

  final Message message;
  final bool mine;

  @override
  Widget build(BuildContext context) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      constraints: BoxConstraints(
        maxWidth: (MediaQuery.sizeOf(context).width - 64) * .75,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: mine ? Tw.purple600 : Tw.gray800,
        borderRadius: BorderRadius.circular(16).copyWith(
          bottomRight: mine ? const Radius.circular(2) : null,
          bottomLeft: mine ? null : const Radius.circular(2),
        ),
      ),
      child: Text(
        message.text,
        style: tx(14, mine ? Colors.white : Tw.gray200),
      ),
    ),
  );
}
