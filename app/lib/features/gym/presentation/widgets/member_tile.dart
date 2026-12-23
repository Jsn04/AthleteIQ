import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../auth/application/auth_providers.dart';
import '../../../squad/data/squad_member.dart';
import '../../application/gym_providers.dart';
import '../../data/gym_session.dart';
import 'log_session_sheet.dart';

/// One member on the floor: who they are, what they last did, and the two
/// things a trainer does from the list -- mark them in or out, and log the
/// session they just finished.
class MemberTile extends ConsumerWidget {
  const MemberTile({
    super.key,
    required this.member,
    this.last,
    this.status,
    this.divider = true,
  });

  final SquadMember member;

  /// Their most recent trainer-logged session, if there is one.
  final GymSession? last;

  /// 'present', 'absent', or null when nobody has marked them today.
  final String? status;

  final bool divider;

  /// Returns false if the write failed, so the row can put itself back.
  Future<bool> _mark(BuildContext context, WidgetRef ref, String to) async {
    final session = ref.read(sessionProvider);
    if (session == null) return false;
    try {
      await ref
          .read(gymRepositoryProvider)
          .mark(
            academyId: session.academyId,
            memberName: member.name,
            status: to,
          );
      ref.invalidate(attendanceProvider);
      return true;
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.message, error: true);
      return false;
    }
  }

  /// What the row says under the name. The last session beats the wellness
  /// line here: on a gym floor the useful question is what they trained,
  /// not how they slept.
  String _line() {
    final s = last;
    if (s == null) return 'No sessions logged yet';
    final when = s.isToday ? 'Today' : relativeDay(s.loggedAt);
    final what = s.muscleLabel.isEmpty ? s.workoutType : s.muscleLabel;
    final mins = s.durationMinutes;
    return [
      when,
      if (what.isNotEmpty) what,
      if (mins != null) '$mins min',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final present = status == 'present';
    final absent = status == 'absent';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              AppAvatar(name: member.name, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            member.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.body(
                              15,
                              weight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        if (member.checkedInToday) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.check_circle_rounded,
                            size: 14,
                            color: AppColors.success,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _line(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body(12.5, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _AttendanceToggle(
                key: ValueKey(member.name),
                status: present
                    ? 'present'
                    : absent
                    ? 'absent'
                    : null,
                onMark: (to) => _mark(context, ref, to),
              ),
              const SizedBox(width: 4),
              GlassIconButton(
                icon: Icons.add_rounded,
                tooltip: 'Log a session for ${member.name}',
                onTap: () async {
                  final saved = await showLogSessionSheet(context, member.name);
                  if (saved == true && context.mounted) {
                    showToast(context, 'Session logged');
                  }
                },
              ),
            ],
          ),
        ),
        if (divider)
          Padding(
            padding: const EdgeInsets.only(left: 68),
            child: Divider(height: 1, color: AppColors.hairline),
          ),
      ],
    );
  }
}

/// Present / Absent as one small segmented control.
///
/// It marks optimistically: the segment moves on the tap and the write
/// goes out behind it, because a trainer running a floor taps down a list
/// of forty and cannot wait for each round trip. A failure puts the
/// segment back and says so, rather than leaving a lie on screen.
class _AttendanceToggle extends StatefulWidget {
  const _AttendanceToggle({
    super.key,
    required this.status,
    required this.onMark,
  });

  /// 'present', 'absent', or null for not yet marked.
  final String? status;
  final Future<bool> Function(String) onMark;

  @override
  State<_AttendanceToggle> createState() => _AttendanceToggleState();
}

class _AttendanceToggleState extends State<_AttendanceToggle> {
  String? _pending;

  @override
  void didUpdateWidget(_AttendanceToggle old) {
    super.didUpdateWidget(old);
    // Once the server agrees, stop overriding it.
    if (widget.status == _pending) _pending = null;
  }

  Future<void> _tap(String to) async {
    setState(() => _pending = to);
    HapticFeedback.selectionClick();
    final ok = await widget.onMark(to);
    if (!ok && mounted) setState(() => _pending = null);
  }

  @override
  Widget build(BuildContext context) {
    final shown = _pending ?? widget.status;
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'present', label: Text('In')),
        ButtonSegment(value: 'absent', label: Text('Out')),
      ],
      selected: shown == null ? const {} : {shown},
      emptySelectionAllowed: true,
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        textStyle: AppType.body(12.5, weight: FontWeight.w600),
      ),
      onSelectionChanged: (next) => _tap(next.first),
    );
  }
}
