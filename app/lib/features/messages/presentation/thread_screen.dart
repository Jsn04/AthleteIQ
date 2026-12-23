import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../application/messages_providers.dart';
import '../data/messages_repository.dart';
import '../../../core/widgets/loader.dart';

/// One conversation. Used as a pushed page from the coach's inbox, and
/// embedded as the athlete's whole Inbox tab.
class ThreadScreen extends ConsumerStatefulWidget {
  const ThreadScreen({
    super.key,
    required this.athleteName,
    this.embedded = false,
  });

  final String athleteName;

  /// True when this is the athlete's tab rather than a pushed page.
  final bool embedded;

  @override
  ConsumerState<ThreadScreen> createState() => _ThreadScreenState();
}

class _ThreadScreenState extends ConsumerState<ThreadScreen> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _markRead() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    try {
      await ref
          .read(messagesRepositoryProvider)
          .markRead(session.academyId, widget.athleteName);
      ref.invalidate(threadsProvider);
    } catch (_) {}
  }

  Future<void> _send() async {
    final session = ref.read(sessionProvider);
    final text = _text.text.trim();
    if (session == null || text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(messagesRepositoryProvider)
          .send(
            academyId: session.academyId,
            athleteName: widget.athleteName,
            sender: session.isCoach ? 'coach' : 'athlete',
            text: text,
          );
      _text.clear();
      ref.invalidate(threadProvider(widget.athleteName));
      ref.invalidate(threadsProvider);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final messages = ref.watch(threadProvider(widget.athleteName));
    final coach = session?.isCoach ?? false;

    return AppScaffold(
      header: AppHeader(
        title: coach ? widget.athleteName : 'Your coach',
        eyebrow: coach ? 'Message' : session?.academyName,
        back: !widget.embedded,
        size: 24,
      ),
      bottomBar: _composer(),
      child: Column(
        children: [
          Expanded(
            child: messages.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: SkeletonList(rows: 4, height: 56),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: NoticeBox(
                  message: '$e',
                  onRetry: () =>
                      ref.invalidate(threadProvider(widget.athleteName)),
                ),
              ),
              data: (list) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Nothing here yet',
                      message: coach
                          ? 'Send the first message.'
                          : 'Your coach has not written yet. You can start.',
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                      itemCount: list.length,
                      itemBuilder: (context, i) => _Bubble(
                        message: list[i],
                        mine: list[i].fromCoach == coach,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer() => BottomActionBar(
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _text,
            textCapitalization: TextCapitalization.sentences,
            minLines: 1,
            maxLines: 4,
            style: AppType.body(14.5, color: AppColors.ink),
            decoration: const InputDecoration(hintText: 'Write a message…'),
            onSubmitted: (_) => _send(),
          ),
        ),
        const SizedBox(width: 10),
        PressScale(
          child: Material(
            color: AppColors.primary,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _sending ? null : _send,
              child: SizedBox(
                width: 50,
                height: 50,
                child: _sending
                    ? const Center(child: BoltLoader.onButton(size: 20))
                    : const Icon(
                        Icons.arrow_upward_rounded,
                        color: Colors.white,
                      ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});

  final Message message;
  final bool mine;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            decoration: BoxDecoration(
              gradient: mine
                  ? const LinearGradient(
                      colors: [Brand.indigo, Brand.indigoDeep],
                    )
                  : null,
              color: mine ? null : AppColors.field,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(mine ? 18 : 5),
                bottomRight: Radius.circular(mine ? 5 : 18),
              ),
              border: mine ? null : Border.all(color: AppColors.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message.text,
                  style: AppType.body(
                    14,
                    color: mine ? Colors.white : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  Fmt.time(message.sentAt),
                  style: AppType.eyebrow(
                    size: 9,
                    color: mine ? Colors.white70 : AppColors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
