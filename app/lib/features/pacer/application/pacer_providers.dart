import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/application/auth_providers.dart';
import '../../messages/application/messages_providers.dart';
import '../data/pacer_repository.dart';

final pacerRepositoryProvider = Provider(
  (ref) => PacerRepository(ref.watch(apiProvider)),
);

/// One bubble in the conversation.
class PacerLine {
  const PacerLine({
    required this.text,
    this.mine = false,
    this.question = '',
    this.reason,
    this.sending = false,
    this.sent = false,
    this.sendFailed = false,
  });

  final String text;
  final bool mine;

  /// The question this answers, so it can be asked again or passed on.
  final String question;

  /// Why there is no real answer. Null when there is one.
  final String? reason;
  final bool sending, sent, sendFailed;

  bool get canRetry => const {'error', 'offline', 'busy'}.contains(reason);

  PacerLine copyWith({bool? sending, bool? sent, bool? sendFailed}) =>
      PacerLine(
        text: text,
        mine: mine,
        question: question,
        reason: reason,
        sending: sending ?? this.sending,
        sent: sent ?? this.sent,
        sendFailed: sendFailed ?? this.sendFailed,
      );
}

typedef PacerState = ({List<PacerLine> lines, bool thinking});

const _sorry = {
  'limit': "That's all the questions I can take today. I'll be back tomorrow.",
  'busy': "I'm getting a lot of questions right now. Give me a minute and try again.",
  'error': 'Something went wrong on my side. Try again in a moment.',
  'offline':
      "I couldn't reach the server. Check your connection and try again.",
  'unknown_athlete':
      "I can't find that athlete's record, so I can't answer about them.",
  'unsure': "I'm not sure about that one.",
};

/// The conversation. It carries on from page to page, and starts again as
/// soon as somebody else signs in.
class PacerNotifier extends Notifier<PacerState> {
  int _person = 0;

  @override
  PacerState build() {
    ref.watch(
      sessionProvider.select((s) => (s?.academyId, s?.role, s?.athleteName)),
    );
    _person++;
    return (lines: const [], thinking: false);
  }

  Future<void> ask(String raw, {String about = ''}) async {
    final me = ref.read(sessionProvider);
    final question = raw.trim();
    if (question.isEmpty || state.thinking || me == null) return;
    final person = _person;
    final said = state.lines
        .where((l) => l.reason == null && l.text.isNotEmpty)
        .toList();
    final history = [
      for (final l in said.skip(said.length > 6 ? said.length - 6 : 0))
        {'role': l.mine ? 'user' : 'assistant', 'text': l.text},
    ];
    state = (
      lines: [
        ...state.lines,
        PacerLine(text: question, mine: true),
      ],
      thinking: true,
    );
    final reply = await ref
        .read(pacerRepositoryProvider)
        .ask(me, question, about: about, history: history);
    // Whoever asked has signed out: their answer is not for the next person.
    if (person != _person) return;
    state = (
      lines: [
        ...state.lines,
        PacerLine(
          text: reply.reason == null
              ? reply.answer
              : _sorry[reply.reason] ?? _sorry['unsure']!,
          reason: reply.reason,
          question: question,
        ),
      ],
      thinking: false,
    );
  }

  /// An athlete passes the question on to their coach, as a message.
  Future<void> sendToCoach(int i) async {
    final me = ref.read(sessionProvider);
    final line = state.lines[i];
    if (me == null || line.sending || line.sent) return;
    final person = _person;
    _patch(i, line.copyWith(sending: true, sendFailed: false));
    var ok = true;
    try {
      await ref
          .read(messagesRepositoryProvider)
          .send(
            academyId: me.academyId,
            athleteName: me.athleteName,
            sender: 'athlete',
            text: line.question,
          );
      ref.invalidate(threadProvider(me.athleteName));
    } catch (_) {
      ok = false;
    }
    if (person != _person) return;
    _patch(i, line.copyWith(sending: false, sent: ok, sendFailed: !ok));
  }

  void _patch(int i, PacerLine line) =>
      state = (lines: [...state.lines]..[i] = line, thinking: state.thinking);
}

final pacerProvider = NotifierProvider<PacerNotifier, PacerState>(
  PacerNotifier.new,
);
