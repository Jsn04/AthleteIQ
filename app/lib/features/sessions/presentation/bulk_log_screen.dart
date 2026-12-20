import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/sports.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../squad/application/squad_providers.dart';

/// Logging the session the squad just did. One set of controls for the whole
/// group, then tap anyone who was not there — a coach with sixty athletes is
/// not filling in sixty forms, and the load numbers are worthless without
/// this screen being quick enough to actually use.
class BulkLogScreen extends ConsumerStatefulWidget {
  const BulkLogScreen({super.key});

  @override
  ConsumerState<BulkLogScreen> createState() => _BulkLogScreenState();
}

class _BulkLogScreenState extends ConsumerState<BulkLogScreen> {
  String _intensity = kIntensities[1];
  int _duration = 60;
  int _rpe = 6;
  final _notes = TextEditingController();
  final _absent = <String>{};
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final session = ref.read(sessionProvider);
    final squad = ref.read(squadProvider).value ?? const [];
    if (session == null || squad.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final count = await ref
          .read(squadRepositoryProvider)
          .bulkLog(
            academyId: session.academyId,
            logs: [
              for (final m in squad)
                {
                  'athlete_name': m.name,
                  'intensity': _intensity,
                  'duration': _absent.contains(m.name) ? 0 : _duration,
                  'attended': !_absent.contains(m.name),
                  'rpe': _rpe,
                  'coach_notes': _notes.text.trim(),
                },
            ],
          );
      ref.invalidate(squadProvider);
      if (!mounted) return;
      // No dead end: the confirmation carries the next thing you would
      // do, rather than leaving a cleared form on screen.
      showToast(
        context,
        'Logged for $count athletes.',
        actionLabel: 'View squad',
        onAction: () => context.go(AppRoutes.home),
      );
      setState(() {
        _absent.clear();
        _notes.clear();
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final squad = ref.watch(squadProvider);
    final present = (squad.value?.length ?? 0) - _absent.length;

    return AppScaffold(
      header: const AppHeader(
        title: "Log today's session",
        eyebrow: 'Training',
      ),
      bottomBar: BottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) ...[
              NoticeBox(message: _error!),
              const SizedBox(height: 12),
            ],
            // The count belongs above the button as plain text, not
            // inside its label. A button that renames itself every time
            // you flip a switch is hard to aim at.
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '$present ${session?.membersWord ?? 'athletes'} '
                '\u00b7 ${_absent.length} absent',
                textAlign: TextAlign.center,
                style: AppType.body(13.5, color: AppColors.inkMuted),
              ),
            ),
            PrimaryButton(
              label: 'Log session',
              busy: _busy,
              onTap: present <= 0 ? null : _save,
            ),
          ],
        ),
      ),
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, navInset(context)),
        children: [
          FadeSlideIn(
            child: AppSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'How hard was it?',
                    style: AppType.body(
                      15,
                      weight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // One connected control rather than four loose chips:
                  // the options are mutually exclusive and there are only
                  // four of them, which is exactly what a segmented
                  // control is for.
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<String>(
                      segments: [
                        for (final i in kIntensities)
                          ButtonSegment(value: i, label: Text(i)),
                      ],
                      selected: {_intensity},
                      showSelectedIcon: false,
                      onSelectionChanged: (next) {
                        HapticFeedback.selectionClick();
                        setState(() => _intensity = next.first);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Divider(color: AppColors.hairline),
                  StepperRow(
                    label: 'Duration',
                    value: _duration,
                    step: 15,
                    min: 15,
                    max: 240,
                    suffix: 'min',
                    onChanged: (v) => setState(() => _duration = v),
                  ),
                  RpeSlider(
                    label: 'Perceived effort',
                    value: _rpe,
                    onChanged: (v) => setState(() => _rpe = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notes,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    style: AppType.body(14, color: AppColors.ink),
                    decoration: const InputDecoration(
                      hintText: 'Notes for the squad (optional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          SectionTitle(
            'Who missed it?',
            trailing: Text(
              '${_absent.length} out',
              style: AppType.eyebrow(size: 10.5, color: AppColors.warning),
            ),
          ),
          squad.when(
            loading: () => const SkeletonList(rows: 5, height: 54),
            error: (e, _) => NoticeBox(message: '$e'),
            data: (list) => list.isEmpty
                ? const EmptyState(
                    icon: Icons.group_off_rounded,
                    title: 'Nobody on the roster',
                    message: 'Add athletes first, then log a session.',
                  )
                : GroupedSection(
                    children: [
                      for (var i = 0; i < list.length; i++)
                        _AttendanceRow(
                          name: list[i].name,
                          present: !_absent.contains(list[i].name),
                          divider: i != list.length - 1,
                          onChanged: (present) => setState(() {
                            if (present) {
                              _absent.remove(list[i].name);
                            } else {
                              _absent.add(list[i].name);
                            }
                          }),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// One name with a switch. A green tick plus the word "PRESENT" on every
/// row meant the common case shouted and the exception was the quiet one;
/// a switch shows the same thing in a control people already read.
class _AttendanceRow extends StatelessWidget {
  const _AttendanceRow({
    required this.name,
    required this.present,
    required this.onChanged,
    required this.divider,
  });

  final String name;
  final bool present;
  final ValueChanged<bool> onChanged;
  final bool divider;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 10, 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: AppType.body(
                  14.5,
                  color: present ? AppColors.ink : AppColors.inkMuted,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            Switch(
              value: present,
              onChanged: (v) {
                HapticFeedback.selectionClick();
                onChanged(v);
              },
            ),
          ],
        ),
      ),
      if (divider)
        Padding(
          padding: const EdgeInsets.only(left: 14),
          child: Divider(height: 1, color: AppColors.hairline),
        ),
    ],
  );
}
