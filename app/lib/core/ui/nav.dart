import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/application/auth_providers.dart';
import '../../features/notifications/application/push_service.dart';
import '../network/api_client.dart';
import '../router/app_routes.dart';

/// Back to the signed-in person's first page, whatever is open on top of it.
void goHome(BuildContext context) => context.go(AppRoutes.home);

/// Out of the portal and back to the sign-in page. The academy stays signed
/// in, as it does on the website.
Future<void> logout(WidgetRef ref) async {
  final athlete = ref.read(sessionProvider)?.isAthlete ?? false;
  final push = ref.read(pushServiceProvider);
  await ref.read(sessionProvider.notifier).clearRole();
  // The next person to hold this phone should not get their reminders.
  if (athlete) await push.unregister();
}

/// Whether the academy may still add to its records. When its trial is over
/// this says so, instead of letting somebody fill in a form that the server
/// will refuse.
bool requireAccess(WidgetRef ref) {
  final left = ref.read(sessionProvider)?.trialTimeLeft;
  if (left == null || !left.isNegative) return true;
  ref.read(accessPausedProvider.notifier).show('Your free trial has expired.');
  return false;
}
