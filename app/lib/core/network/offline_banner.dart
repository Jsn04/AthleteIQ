import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../web/tw.dart';
import 'api_client.dart';
import 'network_status.dart';

/// A thin strip across the top while the app cannot reach the backend. It
/// sits above every screen so no page has to handle it itself.
///
/// It needs both signals to agree: the platform says there is no network
/// *and* a request has actually failed. Either one alone produces a red bar
/// over a working app, which teaches people to ignore it.
///
/// When everything is fine this builds nothing at all. The earlier version
/// kept the bar in the tree at zero height and clipped it, which looks
/// identical but is not: the text stayed in the semantics tree, so a coach
/// using a screen reader was told the app was offline on every screen, all
/// day, including while it was plainly saving their work.
class OfflineBanner extends ConsumerStatefulWidget {
  const OfflineBanner({super.key});

  @override
  ConsumerState<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends ConsumerState<OfflineBanner> {
  /// Set for a few seconds after the connection comes back, so the bar can
  /// say so instead of simply vanishing. People need to be told they can
  /// retry; silence reads as "still broken".
  bool _recovered = false;
  bool _wasOffline = false;

  @override
  Widget build(BuildContext context) {
    final hasNetwork = ref.watch(connectivityProvider).value ?? true;
    final reachable = ref.watch(reachabilityProvider);
    final online = hasNetwork || reachable;

    if (!online && !_wasOffline) {
      _wasOffline = true;
      _recovered = false;
    } else if (online && _wasOffline) {
      _wasOffline = false;
      _recovered = true;
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _recovered = false);
      });
    }

    if (online && !_recovered) return const SizedBox.shrink();

    final good = online;
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: Material(
          color: Colors.transparent,
          child: SafeArea(
            bottom: false,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: double.infinity,
              color: good ? Tw.green400 : Tw.red500,
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Text(
                good ? 'BACK ONLINE' : "YOU'RE OFFLINE — CHANGES WILL NOT SAVE",
                textAlign: TextAlign.center,
                style: tx(
                  10.5,
                  good ? Tw.gray900 : Colors.white,
                  weight: bold,
                  tracking: widest,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
