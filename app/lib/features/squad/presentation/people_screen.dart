import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/sports.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../application/squad_providers.dart';
import '../data/squad_member.dart';
import '../../../core/widgets/icon_tile.dart';

/// The roster: everyone on the books, grouped by sport, with the two things
/// a coach does here — add somebody, or take somebody off.
class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _addSheet() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    final name = TextEditingController();
    var sport = session.isGym ? 'Other' : kSports.first;
    var busy = false;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      // Above the floating tab bar, which is painted by the shell and would
      // otherwise sit on top of the sheet's own button.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'ADD ${session.memberWord.toUpperCase()}',
                style: AppType.display(24),
              ),
              const SizedBox(height: 4),
              Text(
                'Their password will be their first name, surname initial '
                'and 123 — tell them that once.',
                style: AppType.body(12.5),
              ),
              const SizedBox(height: 18),
              LabelledField(
                label: 'Full name',
                controller: name,
                hint: 'Kanika Shah',
                textCapitalization: TextCapitalization.words,
              ),
              if (!session.isGym)
                PickerField(
                  label: 'Sport',
                  value: sport,
                  onTap: () async {
                    final picked = await _pickSport(context, sport);
                    if (picked != null) setSheet(() => sport = picked);
                  },
                ),
              if (error != null) ...[
                NoticeBox(message: error!),
                const SizedBox(height: 12),
              ],
              PrimaryButton(
                label: 'Add',
                busy: busy,
                onTap: () async {
                  if (name.text.trim().isEmpty) {
                    setSheet(() => error = 'Enter a name.');
                    return;
                  }
                  setSheet(() {
                    busy = true;
                    error = null;
                  });
                  try {
                    await ref
                        .read(squadRepositoryProvider)
                        .addAthlete(
                          academyId: session.academyId,
                          name: name.text,
                          sport: sport,
                        );
                    ref.invalidate(squadProvider);
                    if (context.mounted) Navigator.of(context).pop();
                  } on ApiException catch (e) {
                    setSheet(() {
                      busy = false;
                      error = e.isPaymentRequired
                          ? 'This academy is over its plan limit.'
                          : e.message;
                    });
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
    name.dispose();
  }

  Future<String?> _pickSport(BuildContext context, String current) =>
      showModalBottomSheet<String>(
        context: context,
        useRootNavigator: true,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final s in kSports)
                ListTile(
                  leading: SportChip(sport: s, compact: true, size: 30),
                  title: Text(s, style: AppType.body(15, color: AppColors.ink)),
                  trailing: s == current
                      ? Icon(Icons.check_rounded, color: AppColors.primaryDark)
                      : null,
                  onTap: () => Navigator.of(context).pop(s),
                ),
            ],
          ),
        ),
      );

  Future<void> _remove(SquadMember m) async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    final sure = await confirm(
      context,
      title: 'Remove ${Fmt.firstName(m.name)}?',
      message:
          'They come off the roster and stop appearing on the dashboard. '
          'Their past check-ins are kept.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!sure) return;
    try {
      await ref
          .read(squadRepositoryProvider)
          .removeAthlete(session.academyId, m.id);
      ref.invalidate(squadProvider);
      if (mounted) showToast(context, '${Fmt.firstName(m.name)} removed.');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final squad = ref.watch(squadProvider);
    final query = _search.text.trim().toLowerCase();

    return AppScaffold(
      header: AppHeader(
        title: session?.isGym == true ? 'Members' : 'Athletes',
        eyebrow: 'Roster',
        actions: [
          GlassIconButton(
            icon: Icons.person_add_alt_1_rounded,
            tooltip: 'Add',
            onTap: _addSheet,
          ),
        ],
      ),
      onRefresh: () async => ref.refresh(squadProvider.future),
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, navInset(context)),
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            style: AppType.body(15, color: AppColors.ink),
            decoration: InputDecoration(
              hintText: 'Search the roster',
              prefixIcon: Icon(
                Icons.search_rounded,
                size: 20,
                color: AppColors.inkMuted,
              ),
            ),
          ),
          const SizedBox(height: 16),
          squad.when(
            loading: () => const SkeletonList(rows: 7, height: 62),
            error: (e, _) => NoticeBox(
              message: '$e',
              onRetry: () => ref.invalidate(squadProvider),
            ),
            data: (all) {
              final list =
                  all
                      .where(
                        (m) =>
                            query.isEmpty ||
                            m.name.toLowerCase().contains(query),
                      )
                      .toList()
                    ..sort((a, b) => a.name.compareTo(b.name));
              if (list.isEmpty) {
                return EmptyState(
                  icon: Icons.group_add_rounded,
                  title: query.isEmpty ? 'Nobody yet' : 'No match',
                  message: query.isEmpty
                      ? 'Add your first ${session?.memberWord ?? 'athlete'}.'
                      : 'Nothing matches "$query".',
                  action: query.isEmpty
                      ? SizedBox(
                          width: 200,
                          child: PrimaryButton(label: 'Add', onTap: _addSheet),
                        )
                      : null,
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < list.length; i++)
                    FadeSlideIn(
                      index: i,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: AppSurface(
                          radius: 16,
                          shadow: false,
                          padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
                          onTap: () =>
                              context.push(AppRoutes.athlete(list[i].name)),
                          child: Row(
                            children: [
                              AppAvatar(name: list[i].name, size: 40),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      list[i].name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppType.body(
                                        14.5,
                                        weight: FontWeight.w600,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    SportChip(sport: list[i].sport, size: 22),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove',
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: AppColors.inkFaint,
                                ),
                                onPressed: () => _remove(list[i]),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
