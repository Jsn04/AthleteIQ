import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../application/athlete_providers.dart';

/// What a parent is shown. Recovery and effort, in plain words — never the
/// injury-risk verdict. A risk score read by somebody who cannot act on it
/// causes worry, not care, and the coach is the one who should be having
/// that conversation.
class ParentViewScreen extends ConsumerWidget {
  const ParentViewScreen({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final view = ref.watch(parentViewProvider(name));

    return AppScaffold(
      header: AppHeader(
        title: 'For a parent',
        eyebrow: name,
        back: true,
        size: 24,
      ),
      onRefresh: () async => ref.refresh(parentViewProvider(name).future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
        children: [
          view.when(
            loading: () => const SkeletonList(rows: 3, height: 110),
            error: (e, _) => NoticeBox(
              message: '$e',
              onRetry: () => ref.invalidate(parentViewProvider(name)),
            ),
            data: (v) {
              final recovery =
                  (v['recovery_score'] as num?)?.round() ??
                  (v['score'] as num?)?.round();
              final message = (v['message'] ?? v['summary'] ?? '').toString();
              final tips =
                  (v['tips'] as List?)?.map((e) => e.toString()).toList() ??
                  const <String>[];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FadeSlideIn(
                    child: AppSurface(
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
                      child: Column(
                        children: [
                          ReadinessRing(
                            score: recovery,
                            size: 140,
                            label: 'Recovery',
                          ),
                          const SizedBox(height: 16),
                          Text(
                            message.isEmpty
                                ? 'How well ${name.split(' ').first} is '
                                      'recovering between sessions.'
                                : message,
                            textAlign: TextAlign.center,
                            style: AppType.body(14, color: AppColors.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (tips.isNotEmpty) ...[
                    const SectionTitle('What helps at home'),
                    AppSurface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final t in tips)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 9),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.favorite_rounded,
                                    size: 14,
                                    color: AppColors.primaryDark,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(t, style: AppType.body(13.5)),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  NoticeBox(
                    icon: Icons.info_outline_rounded,
                    color: AppColors.primary,
                    message:
                        'This view leaves out injury risk on purpose. If '
                        'there is something to act on, the coach will say so '
                        'directly.',
                  ),
                  if (session?.isCoach == true) ...[
                    const SizedBox(height: 18),
                    GhostButton(
                      label: 'Share with the parent',
                      icon: Icons.ios_share_rounded,
                      onTap: () => SharePlus.instance.share(
                        ShareParams(
                          text:
                              '$name — recovery ${recovery ?? '—'}/100 this '
                              'week.\n\n${message.isEmpty ? '' : message}\n\n'
                              '— ${session?.academyName ?? 'AthleteIQ'}',
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
