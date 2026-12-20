import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/shake.dart';
import '../../../core/widgets/ui_kit.dart';
import 'widgets/landing_parts.dart';
import '../application/auth_providers.dart';

/// Slide the academy gate up over the landing page.
///
/// The form used to sit on the page itself, where the switch and the card
/// took the bottom half of the screen and pushed everything that says what
/// the product does below the fold. In a sheet it is out of the way until
/// somebody wants it, and the keyboard has somewhere to go.
Future<void> showSignInSheet(
  BuildContext context, {
  bool registering = false,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true,
  backgroundColor: Colors.transparent,
  barrierColor: Colors.black.withValues(alpha: 0.72),
  builder: (_) => _SignInSheet(registering: registering),
);

class _SignInSheet extends ConsumerStatefulWidget {
  const _SignInSheet({required this.registering});

  final bool registering;

  @override
  ConsumerState<_SignInSheet> createState() => _SignInSheetState();
}

class _SignInSheetState extends ConsumerState<_SignInSheet> {
  final _formKey = GlobalKey<FormState>();
  final _identity = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _passwordFocus = FocusNode();
  final _shake = GlobalKey<ShakeState>();

  late bool _registering = widget.registering;
  bool _gym = false;
  bool _busy = false;
  bool _showPassword = false;
  bool _showIncluded = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_identity, _password, _name, _email]) {
      c.dispose();
    }
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      final session = _registering
          ? await repo.registerAcademy(
              name: _name.text,
              email: _email.text,
              password: _password.text,
              academyType: _gym ? 'gym' : 'sport',
            )
          : await repo.academyLogin(_identity.text, _password.text);
      await ref.read(sessionProvider.notifier).signIn(session);
      HapticFeedback.mediumImpact();
      // Close the sheet and let the router's redirect take it from here.
      // Navigating again would race it.
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
      _shake.currentState?.shake();
    } catch (_) {
      setState(() => _error = 'Could not reach the server. Try again.');
      _shake.currentState?.shake();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _switchMode(bool registering) {
    if (_registering == registering) return;
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() {
      _registering = registering;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      // Lift the whole sheet over the keyboard rather than letting it cover
      // the button the user is reaching for.
      padding: EdgeInsets.only(bottom: insets),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.grouped,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
          border: Border(top: BorderSide(color: AppColors.outline)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: AppColors.stroke,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  // Moved off the landing page, which now leads with the
                  // brand and headline alone. Still seen, once per sign-in.
                  const Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: PortalStats(),
                  ),
                  _ModeSwitch(
                    registering: _registering,
                    onChanged: _switchMode,
                  ),
                  const SizedBox(height: AppSpace.lg),
                  // Swiping the form sideways changes tab, so the switch is
                  // not the only way in.
                  GestureDetector(
                    onHorizontalDragEnd: (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (v < -250) _switchMode(true);
                      if (v > 250) _switchMode(false);
                    },
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: Shake(key: _shake, child: _form()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _form() => Form(
    key: _formKey,
    child: Column(
      key: ValueKey(_registering),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _registering ? 'START A 14-DAY TRIAL' : 'SIGN IN',
          style: AppType.display(26),
        ),
        const SizedBox(height: 6),
        Text(
          _registering
              ? 'No card needed. Your data is yours, isolated from every '
                    'other academy.'
              : 'Enter your academy credentials to open your dashboard.',
          style: AppType.body(13.5),
        ),
        const SizedBox(height: AppSpace.lg),
        if (_registering) ...[
          LabelledField(
            label: 'Academy name',
            controller: _name,
            hint: 'Team Extreme',
            textCapitalization: TextCapitalization.words,
            validator: (v) => Validate.required(v, 'Academy name'),
          ),
          LabelledField(
            label: 'Email',
            controller: _email,
            hint: 'coach@academy.in',
            keyboardType: TextInputType.emailAddress,
            validator: Validate.email,
            autofillHints: const [AutofillHints.email],
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          _typeChooser(),
          const SizedBox(height: 14),
        ] else
          LabelledField(
            label: 'Email or academy name',
            controller: _identity,
            hint: 'coach@academy.in',
            keyboardType: TextInputType.emailAddress,
            validator: Validate.emailOrName,
            autofillHints: const [AutofillHints.username],
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
        LabelledField(
          label: 'Password',
          controller: _password,
          focusNode: _passwordFocus,
          hint: '••••••••',
          obscure: !_showPassword,
          validator: _registering
              ? Validate.password
              : (v) => Validate.required(v, 'Password'),
          onSubmitted: (_) => _submit(),
          autofillHints: const [AutofillHints.password],
          suffix: IconButton(
            tooltip: _showPassword ? 'Hide password' : 'Show password',
            icon: Icon(
              _showPassword
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              size: 19,
              color: AppColors.inkMuted,
            ),
            onPressed: () => setState(() => _showPassword = !_showPassword),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 4),
          NoticeBox(message: _error!),
          const SizedBox(height: 14),
        ],
        PrimaryButton(
          label: _registering ? 'Create academy' : 'Sign in',
          busy: _busy,
          onTap: _submit,
        ),
        if (_registering) _included(),
      ],
    ),
  );

  /// What used to be a permanent block on the landing page. Nobody reads it
  /// before they have decided to sign up, so it waits behind a chevron on
  /// the tab where it is actually relevant.
  Widget _included() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 6),
      TextButton(
        onPressed: () => setState(() => _showIncluded = !_showIncluded),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text("What's included", style: AppType.body(13)),
            Icon(
              _showIncluded
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded,
              size: 18,
              color: AppColors.inkMuted,
            ),
          ],
        ),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _showIncluded
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in const [
                    'Data isolated per academy — never shared',
                    'Live dashboard — squad check-ins in 30 seconds',
                    'Injury risk from load, sleep and soreness',
                    'Weekly reports parents can actually read',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(line, style: AppType.body(12.5)),
                          ),
                        ],
                      ),
                    ),
                ],
              )
            : const SizedBox(width: double.infinity),
      ),
      _counts(),
      const SizedBox(height: 6),
      Text(
        'Plans and payment live on '
        '${AppConfig.siteUrl.replaceFirst('https://', '')}',
        textAlign: TextAlign.center,
        style: AppType.body(11, color: AppColors.inkFaint),
      ),
    ],
  );

  /// The real number of academies and athletes on the platform. Hidden
  /// while it loads, on failure, and before the first academy exists.
  Widget _counts() {
    final counts = ref.watch(platformCountsProvider).value;
    if (counts == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '${counts.academies} '
        '${counts.academies == 1 ? 'academy' : 'academies'} live · '
        '${counts.athletes} athletes tracked',
        textAlign: TextAlign.center,
        style: AppType.body(11.5, color: AppColors.inkFaint),
      ),
    );
  }

  Widget _typeChooser() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'What do you run?',
        style: AppType.body(15, weight: FontWeight.w600, color: AppColors.ink),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          _typeCard(
            label: 'Sports academy',
            note: 'Squads, sessions, injury risk',
            icon: Icons.sports_handball_rounded,
            selected: !_gym,
            onTap: () => setState(() => _gym = false),
          ),
          const SizedBox(width: 10),
          _typeCard(
            label: 'Gym',
            note: 'Members, attendance, training logs',
            icon: Icons.fitness_center_rounded,
            selected: _gym,
            onTap: () => setState(() => _gym = true),
          ),
        ],
      ),
    ],
  );

  Widget _typeCard({
    required String label,
    required String note,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) => Expanded(
    child: GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.field,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.outline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? AppColors.primaryDark : AppColors.inkMuted,
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: AppType.body(
                13.5,
                weight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(note, style: AppType.body(11.5, height: 1.3)),
          ],
        ),
      ),
    ),
  );
}

/// Two options with a thumb that slides between them, rather than two
/// buttons that swap colour.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.registering, required this.onChanged});

  final bool registering;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AppColors.field,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.outline),
    ),
    child: Stack(
      children: [
        AnimatedAlign(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: registering ? Alignment.centerRight : Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: 0.5,
            child: Container(
              height: 42,
              // Inverted neutral, like every other selected segment in
              // the app, rather than the one brand-gradient thumb.
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
        Row(
          children: [
            _tab('Sign in', !registering, () => onChanged(false)),
            _tab('New academy', registering, () => onChanged(true)),
          ],
        ),
      ],
    ),
  );

  Widget _tab(String label, bool selected, VoidCallback onTap) => Expanded(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 42,
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: AppType.eyebrow(
              size: 11.5,
              color: selected ? AppColors.onInk : AppColors.inkMuted,
            ),
            child: Text(label),
          ),
        ),
      ),
    ),
  );
}
