import '../../../core/network/api_client.dart';

/// One message in a thread between a coach and an athlete.
class Message {
  const Message({
    required this.sender,
    required this.text,
    required this.sentAt,
    this.read = false,
  });

  final String sender; // 'coach' or 'athlete'
  final String text;
  final String sentAt;
  final bool read;

  bool get fromCoach => sender == 'coach';

  factory Message.fromJson(Map<String, dynamic> j) => Message(
    sender: (j['sender'] ?? '').toString(),
    text: (j['text'] ?? '').toString(),
    sentAt: (j['created_at'] ?? '').toString(),
    read: j['read'] == true,
  );
}

/// A coach's inbox row: one athlete, their last message, and how many of
/// theirs are still unread.
class Thread {
  const Thread({
    required this.athleteName,
    required this.lastText,
    required this.lastSender,
    required this.lastAt,
    required this.unreadCount,
  });

  final String athleteName;
  final String lastText;
  final String lastSender;
  final String lastAt;

  /// What the backend reported. Read [unread] instead.
  final int unreadCount;

  /// How many messages in this thread the coach has not read.
  ///
  /// The backend's unread_count counts messages in the thread rather than
  /// messages *to* the coach, so a thread whose last message the coach
  /// sent came back as unread and put a badge on the nav for their own
  /// words. A thread you spoke in last is a thread you have read.
  int get unread => lastSender == 'coach' ? 0 : unreadCount;

  factory Thread.fromJson(Map<String, dynamic> j) => Thread(
    athleteName: (j['athlete_name'] ?? '').toString(),
    lastText: (j['last_text'] ?? '').toString(),
    lastSender: (j['last_sender'] ?? '').toString(),
    lastAt: (j['last_at'] ?? '').toString(),
    unreadCount: (j['unread_count'] as num?)?.toInt() ?? 0,
  );
}

class MessagesRepository {
  MessagesRepository(this.api);

  final ApiClient api;

  Future<List<Thread>> threads(String academyId) async {
    final res = await api.get(
      '/messages/threads',
      query: {'academy_id': academyId},
    );
    final list = res is Map ? res['threads'] : res;
    return list is List
        ? list.whereType<Map<String, dynamic>>().map(Thread.fromJson).toList()
        : const [];
  }

  Future<List<Message>> thread(String academyId, String name) async {
    final res = await api.get(
      '/messages/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId},
    );
    final list = res is Map ? (res['messages'] ?? res['data']) : res;
    return list is List
        ? list.whereType<Map<String, dynamic>>().map(Message.fromJson).toList()
        : const [];
  }

  Future<void> send({
    required String academyId,
    required String athleteName,
    required String sender,
    required String text,
  }) => api.post(
    '/messages',
    {'athlete_name': athleteName, 'sender': sender, 'text': text},
    query: {'academy_id': academyId},
  );

  Future<void> markRead(
    String academyId,
    String athleteName, {
    required String reader,
  }) => api.post(
    '/messages/read',
    {'athlete_name': athleteName, 'reader': reader},
    query: {'academy_id': academyId},
  );
}
