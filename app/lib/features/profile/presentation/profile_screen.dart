import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../notifications/presentation/notifications.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/data/session.dart';
import '../application/profile_providers.dart';
import '../data/athlete_profile.dart';
import 'widgets/change_password.dart';
import 'widgets/photo_picker.dart';
import 'widgets/profile_fields.dart' show PhotoCircle;
import 'widgets/settings_group.dart';

/// The athlete's own tab: who they are, what the academy has on file, how
/// the app looks, and the way out.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  /// The photo just taken, shown while it is on its way.
  Uint8List? _photo;
  bool _sending = false;

  Future<void> _change(Json record, Session me) async {
    final id = record['id'];
    if (id == null || _sending) return;
    final Uint8List? jpeg;
    try {
      jpeg = await pickPhoto(context);
    } on PlatformException {
      if (mounted) {
        await say(
          context,
          "The camera or gallery wouldn't open. Check the app's permissions in your phone's settings.",
        );
      }
      return;
    }
    if (jpeg == null || !mounted) return;
    setState(() {
      _photo = jpeg;
      _sending = true;
    });
    try {
      await ref
          .read(profileRepositoryProvider)
          .savePhoto(me.academyId, id as Object, jpeg);
      ref.invalidate(recordProvider(me.athleteName));
    } on ApiException catch (e) {
      if (!mounted) return;
      _photo = null;
      await say(context, "Your photo didn't save. ${e.message}");
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final loaded = ref.watch(recordProvider(me.athleteName));
    final record = loaded.value;
    final profile = AthleteProfile.of(record ?? const {});
    final key = photoKey(record);
    final photo =
        _photo ?? (key == null ? null : ref.watch(photoProvider(key)).value);
    void edit() => context.push(AppRoutes.editProfile);

    return AppPage(
      title: 'Profile',
      actions: [
        if (record != null)
          RoundIcon(Icons.edit_outlined, label: 'Edit profile', onTap: edit),
      ],
      onRefresh: () async {
        ref.invalidate(recordProvider(me.athleteName));
        await ref.read(recordProvider(me.athleteName).future);
      },
      children: [
        _hero(me, record, profile, photo),
        const Gap(22),
        if (record != null) ...[
          if (profile.completion < 1) ...[
            _completion(profile, edit),
            const Gap(22),
          ],
          Group(
            title: 'About you',
            children: [
              _row(
                'Date of birth',
                profile.dateOfBirth == null
                    ? null
                    : DateFormat('d MMM yyyy').format(profile.dateOfBirth!),
                edit,
              ),
              _row('Gender', profile.gender, edit),
              if (!me.isGym) ...[
                _row('Position or event', profile.position, edit),
                _row('Level', profile.level, edit),
              ],
              _row(
                me.isGym ? 'Working towards' : 'Season goal',
                profile.goal,
                edit,
              ),
            ],
          ),
          const Gap(22),
          Group(
            title: 'Contacts',
            footer: 'Your ${me.staffWord} can see these.',
            children: [
              _row('Your phone', profile.phone, edit),
              if (!me.isGym || profile.parentName.isNotEmpty)
                _row(
                  me.isGym ? 'Emergency contact' : 'Parent',
                  _pair(profile.parentName, profile.parentPhone),
                  edit,
                ),
              if (!me.isGym) _row('Parent email', profile.parentEmail, edit),
              _row(
                'In an emergency',
                _pair(profile.emergencyName, profile.emergencyPhone),
                edit,
              ),
              _row('Medical notes', profile.medicalNotes, edit),
            ],
          ),
          const Gap(22),
        ] else if (loaded.isLoading) ...[
          const Shimmer(height: 180, radius: 22),
          const Gap(22),
        ],
        Group(
          title: 'Sign-in',
          children: [
            RowTile(
              'Change password',
              icon: Icons.lock_outline_rounded,
              onTap: () => showChangePassword(context),
            ),
          ],
        ),
        const Gap(22),
        const NotificationsCard(),
        const Gap(22),
        const AppearanceCard(),
        const Gap(22),
        const HelpAndLogout(),
      ],
    );
  }

  static String _pair(String a, String b) =>
      [a, b].where((s) => s.isNotEmpty).join('\n');

  Widget _row(String title, String? value, VoidCallback edit) {
    final blank = value == null || value.isEmpty;
    return RowTile(
      title,
      value: blank ? null : value,
      trailing: blank
          ? Text('Add', style: tx(14, Tw.indigo400, weight: semibold))
          : null,
      onTap: blank ? edit : null,
    );
  }

  Widget _hero(Session me, Json? record, AthleteProfile p, Uint8List? photo) {
    String n(num? v) => v == null
        ? '–'
        : v == v.roundToDouble()
        ? '${v.round()}'
        : '$v';
    final facts = [
      ('Age', '${p.years ?? '–'}', ''),
      ('Height', n(p.heightCm), p.heightCm == null ? '' : 'cm'),
      ('Weight', n(p.weightKg), p.weightKg == null ? '' : 'kg'),
    ];
    return Stage(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
      centre: const Offset(.5, .3),
      child: Column(
        children: [
          OnSeen(
            duration: const Duration(milliseconds: 1300),
            builder: (_, t, child) => CustomPaint(
              painter: _Ring(t),
              child: Padding(padding: const EdgeInsets.all(7), child: child),
            ),
            child: PhotoCircle(
              name: me.athleteName,
              photo: photo,
              busy: _sending,
              size: 108,
              onPick: () => record == null ? null : _change(record, me),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            me.athleteName,
            textAlign: TextAlign.center,
            style: tx(
              25,
              Colors.white,
              weight: bold,
              tracking: tight,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (me.sport.isNotEmpty) me.sport,
              if (p.position.isNotEmpty) p.position,
            ].join('  ·  '),
            textAlign: TextAlign.center,
            style: tx(14.5, Stage.muted),
          ),
          const SizedBox(height: 2),
          Text(
            me.academyName,
            textAlign: TextAlign.center,
            style: tx(13, Stage.faint),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              for (final (i, (label, value, unit)) in facts.indexed) ...[
                if (i > 0)
                  Container(
                    width: 1,
                    height: 34,
                    color: Colors.white.withValues(alpha: .1),
                  ),
                Expanded(
                  child: Column(
                    children: [
                      Text.rich(
                        TextSpan(
                          text: value,
                          children: [
                            if (unit.isNotEmpty)
                              TextSpan(
                                text: ' $unit',
                                style: tx(12, Stage.muted, height: 1),
                              ),
                          ],
                        ),
                        style: score(28, Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(label, style: tx(12, Stage.faint)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _completion(AthleteProfile p, VoidCallback edit) => AppCard(
    onTap: edit,
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Profile ${(p.completion * 100).round()}% complete',
                style: tx(15, Tw.ink, weight: bold),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Tw.gray600),
          ],
        ),
        const SizedBox(height: 10),
        GrowBar(value: p.completion, colour: Tw.indigo500),
        const SizedBox(height: 10),
        Text(
          'Still to add: ${p.missing.take(3).join(', ').toLowerCase()}'
          '${p.missing.length > 3 ? ' and ${p.missing.length - 3} more' : ''}',
          style: tx(13, Tw.gray500, height: 1.4),
        ),
      ],
    ),
  );
}

/// Draws itself round the photo.
class _Ring extends CustomPainter {
  const _Ring(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawArc(
    (Offset.zero & size).deflate(1.5),
    -1.5708,
    6.2832 * t,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF818CF8),
  );

  @override
  bool shouldRepaint(_Ring old) => old.t != t;
}
