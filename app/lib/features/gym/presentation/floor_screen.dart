import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../squad/application/squad_providers.dart';
import '../application/gym_providers.dart';
import 'widgets/member_tile.dart';

/// The trainer's first screen: who is in, who is out, and what the floor
/// has done today. The sport side's equivalent is SquadScreen.
class FloorScreen extends ConsumerStatefulWidget {
  const FloorScreen({super.key});

  @override
  ConsumerState<FloorScreen> createState() => _FloorScreenState();
}

class _FloorScreenState extends ConsumerState<FloorScreen> {
  final _search = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static String _greeting(String who) {
    final h = DateTime.now().hour;
    final part = h < 12
        ? 'Good morning'
        : h < 17
        ? 'Good afternoon'
        : 'Good evening';
    return '$part, $who';
  }

  Future<void> _refresh() async {
    ref.invalidate(squadProvider);
    ref.invalidate(gymSessionsProvider);
    ref.invalidate(attendanceProvider);
    await ref.read(gymSessionsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final members = ref.watch(squadProvider);
    final last = ref.watch(lastSessionProvider);
    final attendance = ref.watch(attendanceProvider).value ?? const {};
    final loggedToday = ref.watch(sessionsTodayProvider);
    final absent = ref.watch(absentTodayProvider);
    final query = _search.text.trim().toLowerCase();

    return AppScaffold(
      floatingNav: true,
      onRefresh: _refresh,
      header: AppHeader(
        title: _greeting(session?.staffWord ?? 'trainer'),
        eyebrow: session?.academyName,
        actions: [
          GlassIconButton(
            icon: _searching ? Icons.close_rounded : Icons.search_rounded,
            tooltip: _searching ? 'Close search' : 'Search members',
            onTap: () => setState(() {
              _searching = !_searching;
              if (!_searching) _search.clear();
            }),
          ),
        ],
      ),
      child: members.when(
        loading: () => const SkeletonRows(),
        error: (_, _) =>
            ErrorState(title: 'Could not load the floor', onRetry: _refresh),
        data: (all) {
          final shown = query.isEmpty
              ? all
              : all.where((m) => m.name.toLowerCase().contains(query)).toList();
          final inToday = all.where((m) => m.checkedInToday).length;

          return ListView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, navInset(context)),
            children: [
              if (_searching)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: TextField(
                    controller: _search,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    style: AppType.body(15, color: AppColors.ink),
                    decoration: InputDecoration(
                      hintText: 'Search by name',
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: AppColors.inkMuted,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              _stats(all.length, inToday, absent, loggedToday),
              const SizedBox(height: 20),
              SectionTitle(
                'Members',
                trailing: shown.length == all.length
                    ? null
                    : Text(
                        '${shown.length} of ${all.length}',
                        style: AppType.body(12, color: AppColors.inkMuted),
                      ),
              ),
              if (shown.isEmpty)
                EmptyState(
                  icon: Icons.group_outlined,
                  title: query.isEmpty
                      ? 'No members yet'
                      : 'No one by that name',
                  message: query.isEmpty
                      ? 'Add your first member on the People tab, then log '
                            'their first session here.'
                      : 'Try a shorter search.',
                )
              else
                GroupedSection(
                  children: [
                    for (var i = 0; i < shown.length; i++)
                      MemberTile(
                        member: shown[i],
                        last: last[shown[i].name.trim().toLowerCase()],
                        status: attendance[shown[i].name.trim().toLowerCase()],
                        divider: i != shown.length - 1,
                      ),
                  ],
                ),
              const SizedBox(height: 10),
            ],
          );
        },
      ),
    );
  }

  Widget _stats(int total, int inToday, int absent, int logged) => Row(
    children: [
      Expanded(
        child: StatTile(value: '$total', label: 'Members'),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: StatTile(
          value: '$inToday',
          label: 'Checked in',
          color: AppColors.success,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: StatTile(
          value: '$absent',
          label: 'Absent',
          color: absent == 0 ? null : AppColors.danger,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: StatTile(
          value: '$logged',
          label: 'Logged',
          note: 'today',
          color: AppColors.primaryDark,
        ),
      ),
    ],
  );
}
