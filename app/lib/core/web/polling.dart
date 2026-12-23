import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Quietly asks for fresh data while a page is open, as the website does.
/// It rests while another page is on top or the app is in the background.
mixin Polling<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  Timer? _timer;

  Duration get every => const Duration(seconds: 30);
  void poll();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(every, (_) {
      final awake = WidgetsBinding.instance.lifecycleState;
      if (awake != null && awake != AppLifecycleState.resumed) return;
      if (ModalRoute.of(context)?.isCurrent ?? true) poll();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
