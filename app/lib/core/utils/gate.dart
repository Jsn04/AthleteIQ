import 'dart:async';
import 'dart:collection';

/// Lets a few jobs run at once and queues the rest. A squad of sixty means a
/// hundred and twenty AI calls, and a cheap phone drops most of them when
/// they all open at the same moment.
class Gate {
  Gate(this.width);

  final int width;
  int _running = 0;
  final _waiting = Queue<Completer<void>>();

  Future<T> run<T>(Future<T> Function() job) async {
    if (_running >= width) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    } else {
      _running++;
    }
    try {
      return await job();
    } finally {
      // Hand the place straight to the next in line, or give it up.
      _waiting.isEmpty ? _running-- : _waiting.removeFirst().complete();
    }
  }
}
