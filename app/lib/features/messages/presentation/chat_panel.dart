import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/polling.dart';
import '../../../core/ui/form.dart' show Spinner;
import '../../../core/ui/kit.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/motion.dart' show stillness;
import '../../auth/application/auth_providers.dart';
import '../application/messages_providers.dart';
import '../data/messages_repository.dart';

/// One conversation, in a panel over the page it was opened from.
Future<void> showChat(BuildContext context, String athleteName) =>
    showSheet<void>(
      context,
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

    final staff = me?.isGym ?? false ? 'Trainer' : 'Coach';
    final who = me?.isCoach ?? false
        ? widget.athleteName
        : 'Your ${staff.toLowerCase()}';
    final ready = _text.text.trim().isNotEmpty && !_sending;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .82,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 12, 12),
            child: Row(
              children: [
                Avatar(me?.isCoach ?? false ? who : staff, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    who,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tx(18, Tw.ink, weight: bold, tracking: -.02),
                  ),
                ),
                CloseX(onTap: () => Navigator.of(context).pop()),
              ],
            ),
          ),
          Divider(height: 1, color: Tw.gray700),
          Expanded(
            child: all.isEmpty
                ? Center(
                    child: thread.isLoading && !thread.hasValue
                        ? const Spinner(size: 28)
                        : const Empty(
                            icon: Icons.waving_hand_outlined,
                            title: 'Say hello',
                            text: 'Only the two of you can read this.',
                          ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    itemCount: all.length,
                    itemBuilder: (_, i) {
                      final day = _dayOf(all[i]);
                      final newDay = i == 0 || day != _dayOf(all[i - 1]);
                      final last =
                          i == all.length - 1 ||
                          all[i + 1].sender != all[i].sender ||
                          _dayOf(all[i + 1]) != day;
                      return Column(
                        children: [
                          if (newDay && day.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Text(
                                day,
                                style: tx(
                                  12.5,
                                  Tw.gray500,
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ),
                          _Line(
                            all[i],
                            key: ValueKey('${all[i].sentAt} $i'),
                            mine: all[i].sender == me?.role,
                            last: last,
                          ),
                        ],
                      );
                    },
                  ),
          ),
          if (_failed)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'That did not send. Try again.',
                  style: tx(13, Tw.rose400),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 12),
            child: Row(
              children: [
                Expanded(
                  child: AppInput(
                    controller: _text,
                    hint: 'Message',
                    capitals: TextCapitalization.sentences,
                    action: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedScale(
                  scale: ready ? 1 : .88,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: RoundIcon(
                    Icons.arrow_upward_rounded,
                    label: 'Send',
                    size: 48,
                    fill: ready ? Tw.indigo600 : Tw.gray850,
                    colour: ready ? Colors.white : Tw.gray500,
                    onTap: ready ? _send : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _dayOf(Message m) => m.sentAt.isEmpty ? '' : Fmt.ago(m.sentAt);
}

/// One message. It grows out of the corner it was sent from.
class _Line extends StatelessWidget {
  const _Line(
    this.message, {
    super.key,
    required this.mine,
    required this.last,
  });

  final Message message;
  final bool mine;

  /// The last of a run by the same person, which carries the time.
  final bool last;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: stillness(context) ? 1 : 0, end: 1),
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.scale(
        scale: .92 + .08 * t,
        alignment: mine ? Alignment.bottomRight : Alignment.bottomLeft,
        child: child,
      ),
    ),
    child: Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .76,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            decoration: BoxDecoration(
              color: mine ? Tw.indigo600 : Tw.gray850,
              borderRadius: BorderRadius.circular(20).copyWith(
                bottomRight: mine && last ? const Radius.circular(6) : null,
                bottomLeft: !mine && last ? const Radius.circular(6) : null,
              ),
            ),
            child: Text(
              message.text,
              style: tx(15, mine ? Colors.white : Tw.gray200, height: 1.4),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(6, last ? 4 : 0, 6, last ? 12 : 4),
            child: last
                ? Text(Fmt.time(message.sentAt), style: tx(12, Tw.gray500))
                : null,
          ),
        ],
      ),
    ),
  );
}
