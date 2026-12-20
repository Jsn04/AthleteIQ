import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../application/messages_providers.dart';
import 'thread_screen.dart';

/// The coach sees every conversation. An athlete has only one, so the tab
/// opens straight into it rather than making them tap a list of one.
class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session == null) return const SizedBox.shrink();

    if (!session.isCoach) {
      return ThreadScreen(athleteName: session.athleteName, embedded: true);
    }

    final threads = ref.watch(threadsProvider);
    return AppScaffold(
      header: const AppHeader(title: 'Inbox', eyebrow: 'Messages'),
      onRefresh: () async => ref.refresh(threadsProvider.future),
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, navInset(context)),
        children: [
          threads.when(
            loading: () => const SkeletonList(rows: 5, height: 76),
            error: (e, _) => NoticeBox(
              message: '$e',
              onRetry: () => ref.invalidate(threadsProvider),
            ),
            data: (list) => list.isEmpty
                ? EmptyState(
                    icon: Icons.forum_outlined,
                    title: 'No messages yet',
                    message:
                        'Open any ${session.memberWord} and tap Message to '
                        'start a conversation.',
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < list.length; i++)
                        FadeSlideIn(
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: AppSurface(
                              radius: 18,
                              shadow: false,
                              onTap: () => context.push(
                                AppRoutes.thread(list[i].athleteName),
                              ),
                              child: Row(
                                children: [
                                  AppAvatar(
                                    name: list[i].athleteName,
                                    size: 42,
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          list[i].athleteName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppType.body(
                                            14.5,
                                            weight: FontWeight.w700,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${list[i].lastSender == 'coach' ? 'You: ' : ''}'
                                          '${list[i].lastText}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppType.body(12.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        Fmt.ago(list[i].lastAt),
                                        style: AppType.eyebrow(size: 9.5),
                                      ),
                                      const SizedBox(height: 6),
                                      if (list[i].unread > 0)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.primary,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            '${list[i].unread}',
                                            style: AppType.eyebrow(
                                              size: 10,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
