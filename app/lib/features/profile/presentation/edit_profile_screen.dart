import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart' show LoadFailed;
import '../../auth/application/auth_providers.dart';
import '../application/profile_providers.dart';
import '../data/athlete_profile.dart';
import 'widgets/profile_fields.dart';

/// Everything about yourself on one page, to change.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  static const _steps = [
    ProfileStep.about,
    ProfileStep.sport,
    ProfileStep.contacts,
  ];

  ProfileDraft? _draft;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _draft?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final me = ref.read(sessionProvider);
    final draft = _draft;
    final id = draft?.was.id;
    if (me == null || draft == null || id == null || _busy) return;
    for (final s in _steps) {
      if (!draft.check(s)) {
        HapticFeedback.heavyImpact();
        setState(() => _error = draft.errors.values.first);
        return;
      }
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(profileRepositoryProvider)
          .save(me.academyId, id, draft.toJson());
      final body = draft.toJson();
      // Everything is read by name, so the new one goes in before a refresh.
      await ref
          .read(sessionProvider.notifier)
          .setRole(
            me.role,
            athleteName: '${body['name']}',
            sport: '${body['sport']}',
          );
      ref.invalidate(recordProvider('${body['name']}'));
      HapticFeedback.mediumImpact();
      if (mounted) context.pop();
      return;
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final record = ref.watch(recordProvider(me.athleteName));
    // What is being typed stays, whatever a refresh brings.
    if (record.value case final r? when _draft == null) {
      _draft = ProfileDraft(from: AthleteProfile.of(r), gym: me.isGym);
    }
    final draft = _draft;
    return AppPage(
      title: 'Edit profile',
      pacer: false,
      bottom: draft == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null) ...[
                      FormError(_error!),
                      const SizedBox(height: 10),
                    ],
                    AppButton(
                      _busy ? 'Saving' : 'Save changes',
                      onTap: _save,
                      busy: _busy,
                      fill: Tw.indigo600,
                      wide: true,
                    ),
                  ],
                ),
              ),
            ),
      children: [
        if (draft == null)
          record.isLoading
              ? const PageSkeleton()
              : LoadFailed(
                  onRetry: () => ref.invalidate(recordProvider(me.athleteName)),
                )
        else
          for (final s in _steps) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
              child: SectionLabel(s.title),
            ),
            AppCard(child: ProfileFields(draft, s, joining: false)),
            const Gap(14),
          ],
      ],
    );
  }
}
