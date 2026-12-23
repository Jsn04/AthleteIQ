import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/format.dart';
import '../../../core/web/web_kit.dart';
import '../../../core/widgets/motion.dart' show stillness;
import '../../auth/application/auth_providers.dart';
import '../../auth/data/session.dart';
import '../application/pacer_providers.dart';
import 'pixel_skater.dart';

const _support = 'support@athleteiq.in';

typedef _Talk = ({String sub, String hello, List<String> chips, String note});

/// The same words as the website, for whoever is holding the phone.
_Talk _talk(Session me, String about) {
  final first = Fmt.firstName(me.athleteName);
  if (me.isParent) {
    return (
      sub: "Help with your child's page",
      hello:
          "Hi, I'm Pacer. Ask me how $first is doing, or what any number on this page means.",
      chips: const [
        'Is my child ready to train?',
        'How can we help recovery at home?',
        'What does readiness mean?',
        'Where is the weekly report?',
      ],
      note: "AI answer from your child's check-ins. It doesn't replace their coach or a doctor.",
    );
  }
  if (me.isAthlete) {
    return (
      sub: me.isGym
          ? 'Your training assistant'
          : 'Your training and recovery assistant',
      hello:
          "Hi $first, I'm Pacer. Ask me how you're doing, how hard to go today, or what any number here means.",
      chips: const [
        'How am I doing today?',
        'How hard should I train today?',
        'What does ACWR mean?',
        'How can I recover better?',
      ],
      note:
          'AI answer from your own check-ins. For pain or an injury, tell your ${me.staffWord}.',
    );
  }
  return (
    sub: me.isGym ? 'Your gym assistant' : 'Your squad assistant',
    hello: "Hi, I'm Pacer. Ask me who needs attention, how someone is doing, or how to do something in AthleteIQ.",
    chips: [
      if (about.isNotEmpty) 'How is ${Fmt.firstName(about)} doing?',
      'Which ${me.membersWord} need attention today?',
      "Who hasn't checked in today?",
      'How do I log a session?',
      'What does ACWR mean?',
    ].take(4).toList(),
    note: 'AI answer from the data on your dashboard.',
  );
}

class PacerChat extends ConsumerStatefulWidget {
  const PacerChat({super.key, this.about = ''});

  final String about;

  @override
  ConsumerState<PacerChat> createState() => _PacerChatState();
}

class _PacerChatState extends ConsumerState<PacerChat> {
  final _text = TextEditingController();
  final _scroll = ScrollController();

  /// Lines already on screen when the chat was opened do not speak again.
  late final int _old = ref.read(pacerProvider).lines.length;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _toEnd(jump: true));
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd({bool jump = false}) {
    if (!_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    jump || stillness(context)
        ? _scroll.jumpTo(end)
        : _scroll.animateTo(
            end,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
          );
  }

  void _ask(String question) {
    if (ref.read(pacerProvider).thinking) return;
    _text.clear();
    ref.read(pacerProvider.notifier).ask(question, about: widget.about);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    final chat = ref.watch(pacerProvider);
    ref.listen(
      pacerProvider,
      (_, _) => WidgetsBinding.instance.addPostFrameCallback((_) => _toEnd()),
    );
    if (me == null) return const SizedBox.shrink();
    final talk = _talk(me, widget.about);

    return Scaffold(
      backgroundColor: Tw.gray900,
      body: Column(
        children: [
          _header(talk),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              children: [
                _Bubble(text: talk.hello, speak: _old == 0),
                for (final (i, line) in chat.lines.indexed)
                  _Bubble(
                    key: ValueKey(i),
                    text: line.text,
                    mine: line.mine,
                    speak: i >= _old,
                    note: line.mine || line.reason != null ? null : talk.note,
                    action: line.mine
                        ? null
                        : _next(me, line, i, chat.thinking),
                  ),
                if (chat.thinking) const _Thinking(),
              ],
            ),
          ),
          _composer(talk, chat),
        ],
      ),
    );
  }

  Widget _header(_Talk talk) => Container(
    padding: EdgeInsets.fromLTRB(
      16,
      12 + MediaQuery.viewPaddingOf(context).top,
      12,
      12,
    ),
    decoration: const BoxDecoration(
      color: Tw.navy,
      border: Border(bottom: BorderSide(color: Tw.gray700)),
    ),
    child: Row(
      children: [
        const _Face(40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pacer',
                style: tx(16, Colors.white, weight: black, height: 1.25),
              ),
              Text(talk.sub, style: tx(12, Tw.gray400)),
            ],
          ),
        ),
        CloseX(onTap: () => Navigator.of(context).pop()),
      ],
    ),
  );

  /// What to do with an answer, or without one.
  Widget? _next(Session me, PacerLine line, int i, bool thinking) {
    Widget link(String label, VoidCallback? onTap) => Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 10, 12, 4),
          child: Text(label, style: tx(12, Tw.indigo300, weight: bold)),
        ),
      ),
    );
    if (line.canRetry) {
      return link('Try again', thinking ? null : () => _ask(line.question));
    }
    if (me.isAthlete) {
      if (line.sent) {
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '✓ Sent to your ${me.staffWord}. The reply comes in Messages.',
            style: tx(12, Tw.emerald400, weight: bold),
          ),
        );
      }
      return link(
        line.sending
            ? 'Sending...'
            : line.sendFailed
            ? "That didn't send. Try again"
            : 'Send this question to my ${me.staffWord} →',
        () => ref.read(pacerProvider.notifier).sendToCoach(i),
      );
    }
    if (line.reason == null) return null;
    if (me.isParent) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          "Your child's coach is the best person to ask.",
          style: tx(12, Tw.gray400),
        ),
      );
    }
    return link(
      'Email AthleteIQ support →',
      () => launchUrl(
        Uri.parse(
          'mailto:$_support?subject=${Uri.encodeComponent('A question about AthleteIQ')}'
          '&body=${Uri.encodeComponent(line.question)}',
        ),
      ),
    );
  }

  Widget _composer(_Talk talk, PacerState chat) => Container(
    padding: EdgeInsets.fromLTRB(
      12,
      12,
      12,
      12 +
          (MediaQuery.viewInsetsOf(context).bottom > 0
              ? 0
              : MediaQuery.viewPaddingOf(context).bottom),
    ),
    decoration: const BoxDecoration(
      color: Tw.gray900,
      border: Border(top: BorderSide(color: Tw.gray700)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (chat.lines.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in talk.chips)
                  WebButton(
                    c,
                    onTap: () => _ask(c),
                    fill: Tw.indigo500.withValues(alpha: .1),
                    border: Tw.indigo500.withValues(alpha: .3),
                    colour: Tw.indigo200,
                    radius: 99,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                  ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: WebInput(
                controller: _text,
                hint: 'Ask Pacer...',
                fill: Tw.gray800,
                maxLength: 500,
                capitals: TextCapitalization.sentences,
                onSubmitted: _ask,
              ),
            ),
            const SizedBox(width: 8),
            WebButton(
              'Ask',
              onTap: _text.text.trim().isEmpty || chat.thinking
                  ? null
                  : () => _ask(_text.text),
              fill: Tw.indigo600,
              size: 14,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            ),
          ],
        ),
      ],
    ),
  );
}

class _Face extends StatelessWidget {
  const _Face(this.size);

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Tw.navy,
      shape: BoxShape.circle,
      border: Border.all(color: Tw.indigo500, width: 2),
    ),
    child: PixelSkater(head: true, block: size / 19),
  );
}

/// One line. It slides in from its own side, and an answer's words come up
/// one after another.
class _Bubble extends StatefulWidget {
  const _Bubble({
    super.key,
    required this.text,
    this.mine = false,
    this.speak = true,
    this.note,
    this.action,
  });

  final String text;
  final bool mine;
  final bool speak;
  final String? note;
  final Widget? action;

  @override
  State<_Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<_Bubble> with SingleTickerProviderStateMixin {
  static const _slide = 500, _wait = 120, _fade = 300;

  late final List<String> _words = widget.text.split(' ');
  late final double _step = (1700 / _words.length).clamp(0, 38).toDouble();
  late final int _total = widget.mine
      ? _slide
      : (_wait + _words.length * _step + _fade).round().clamp(_slide, 4000);
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _total),
  );
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    widget.speak && !stillness(context) ? _c.forward() : _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _spoken() => AnimatedBuilder(
    animation: _c,
    builder: (context, _) {
      final now = _c.value * _total;
      return Text.rich(
        TextSpan(
          children: [
            for (final (i, w) in _words.indexed)
              TextSpan(
                text: '$w ',
                style: TextStyle(
                  color: Tw.gray100.withValues(
                    alpha: ((now - _wait - i * _step) / _fade).clamp(0, 1),
                  ),
                ),
              ),
          ],
        ),
        semanticsLabel: widget.text,
        style: tx(14, Tw.gray100, height: relaxed),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final mine = widget.mine;
    final box = Flexible(
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .76,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? Tw.indigo600 : Tw.gray800,
          border: mine ? null : Border.all(color: Tw.gray700),
          borderRadius: BorderRadius.circular(16).copyWith(
            bottomRight: mine ? const Radius.circular(6) : null,
            bottomLeft: mine ? null : const Radius.circular(6),
          ),
        ),
        child: mine
            ? Text(widget.text, style: tx(14, Colors.white, height: relaxed))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _spoken(),
                  if (widget.note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        widget.note!,
                        style: tx(11, Tw.gray400, height: 1.375),
                      ),
                    ),
                  ?widget.action,
                ],
              ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AnimatedBuilder(
        animation: _c,
        child: Row(
          mainAxisAlignment: mine
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!mine) ...[const _Face(28), const SizedBox(width: 8)],
            box,
          ],
        ),
        builder: (context, child) {
          final t = const Cubic(
            .2,
            .8,
            .2,
            1,
          ).transform((_c.value * _total / _slide).clamp(0, 1));
          return Opacity(
            opacity: t.clamp(0, 1),
            child: Transform.translate(
              offset: Offset((mine ? 26 : -26) * (1 - t), 14 * (1 - t)),
              child: child,
            ),
          );
        },
      ),
    );
  }
}

class _Thinking extends StatefulWidget {
  const _Thinking();

  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!stillness(context)) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'Pacer is finding the answer',
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const _Face(28),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            color: Tw.gray800,
            border: Border.all(color: Tw.gray700),
            borderRadius: BorderRadius.circular(16)
                .copyWith(bottomLeft: const Radius.circular(6)),
          ),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => Row(
              children: [
                for (var i = 0; i < 3; i++) _dot((_c.value - i * .127) % 1),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _dot(double t) {
    final up = t < .6 ? 1 - ((t - .3).abs() / .3) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Transform.translate(
        offset: Offset(0, -4 * up),
        child: Opacity(
          opacity: .4 + .6 * up,
          child: Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: Tw.indigo300,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
