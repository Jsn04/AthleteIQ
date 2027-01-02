import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/live_motion.dart';
import '../../../core/ui/step_lanes.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/motion.dart' show stillness;
import '../../auth/application/auth_providers.dart';
import '../../auth/data/session.dart';
import '../application/profile_providers.dart';
import 'widgets/profile_fields.dart';

/// A new athlete makes their own profile, one page of questions at a time.
class JoinScreen extends ConsumerStatefulWidget {
  const JoinScreen({super.key});

  @override
  ConsumerState<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends ConsumerState<JoinScreen> {
  static const _steps = ProfileStep.values;

  late final _draft = ProfileDraft(
    joining: true,
    gym: ref.read(sessionProvider)?.isGym ?? false,
  );
  final _pages = PageController();
  int _at = 0;
  bool _busy = false;
  String? _error;

  /// Set once the server has them: name and sport, to sign in with.
  ({String name, String sport, String pass})? _in;

  @override
  void dispose() {
    _draft.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _go(int to) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _at = to;
      _error = null;
    });
    stillness(context)
        ? _pages.jumpToPage(to)
        : _pages.animateToPage(
            to,
            duration: const Duration(milliseconds: 460),
            curve: const Cubic(.18, .9, .24, 1),
          );
  }

  void _back() {
    if (_busy) return;
    _at == 0 ? context.pop() : _go(_at - 1);
  }

  Future<void> _next() async {
    if (!_draft.check(_steps[_at])) {
      HapticFeedback.heavyImpact();
      return;
    }
    if (_at < _steps.length - 1) return _go(_at + 1);
    final me = ref.read(sessionProvider);
    if (me == null || _busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(profileRepositoryProvider);
    try {
      final made = await repo.join(me.academyId, _draft.toJson(joining: true));
      final id = made['id'], photo = _draft.photo;
      if (id != null && photo != null) {
        // The profile is what matters. A photo can be added again later.
        try {
          await repo.savePhoto(
            me.academyId,
            id as Object,
            photo,
            pass: '${made['pass'] ?? ''}',
          );
        } catch (_) {}
      }
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(
        () => _in = (
          name: '${made['name'] ?? _draft.name.text.trim()}',
          sport: '${made['sport'] ?? ''}',
          pass: '${made['pass'] ?? ''}',
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _enter() async {
    final router = GoRouter.of(context);
    final who = _in!;
    await ref
        .read(sessionProvider.notifier)
        .setRole(
          Session.roleAthlete,
          athleteName: who.name,
          sport: who.sport,
          pass: who.pass,
        );
    router.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final academy = ref.watch(sessionProvider)?.academyName ?? '';
    if (_in case final who?) return _welcome(who.name, academy);
    final last = _at == _steps.length - 1;
    return PopScope(
      canPop: _at == 0 && !_busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        backgroundColor: Tw.gray900,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 20, 0),
                child: Row(
                  children: [
                    RoundIcon(
                      _at == 0 ? Icons.close_rounded : Icons.arrow_back_rounded,
                      label: _at == 0 ? 'Close' : 'Back',
                      onTap: _back,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: StepLanes(at: _at, of: _steps.length),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      '${_at + 1} of ${_steps.length}',
                      style: tx(13, Tw.gray500, weight: semibold),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final s in _steps)
                      SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              s.title,
                              style: tx(
                                30,
                                Tw.ink,
                                weight: bold,
                                tracking: -.03,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              s.text,
                              style: tx(15, Tw.gray400, height: 1.45),
                            ),
                            const SizedBox(height: 28),
                            ProfileFields(_draft, s),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: FormError(_error!),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: AppButton(
                  _busy
                      ? 'Creating your profile'
                      : last
                      ? 'Create profile'
                      : 'Continue',
                  onTap: _next,
                  busy: _busy,
                  fill: Tw.indigo600,
                  wide: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _welcome(String name, String academy) => PopScope(
    canPop: false,
    child: Scaffold(
      backgroundColor: Tw.gray900,
      body: Stack(
        children: [
          const Positioned.fill(
            child: TrackLanes(centre: Offset(.5, .34), glow: .45),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  const DrawnTick(size: 112),
                  const SizedBox(height: 30),
                  Text(
                    "You're in, ${Fmt.firstName(name)}",
                    textAlign: TextAlign.center,
                    style: tx(
                      30,
                      Tw.ink,
                      weight: bold,
                      tracking: -.03,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${academy.isEmpty ? 'Your academy' : academy} can see your profile now. Next time, sign in with your full name and the password you chose.',
                    textAlign: TextAlign.center,
                    style: tx(15, Tw.gray400, height: 1.5),
                  ),
                  const Spacer(flex: 3),
                  AppButton(
                    'Start training',
                    onTap: _enter,
                    fill: Tw.indigo600,
                    wide: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
