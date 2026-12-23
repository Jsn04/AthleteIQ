/// Lets an async action run once at a time. A second call made while the
/// first is still going is ignored, not queued.
///
/// For things like opening a sheet: two quick taps should open one sheet,
/// not stack a second on top of the first.
class SingleFlight {
  bool _running = false;

  bool get running => _running;

  /// Runs [action] unless one is already in flight. Returns whether it ran.
  Future<bool> run(Future<void> Function() action) async {
    if (_running) return false;
    _running = true;
    try {
      await action();
      return true;
    } finally {
      // Released even if the action throws, or the screen would never
      // open that sheet again.
      _running = false;
    }
  }
}
