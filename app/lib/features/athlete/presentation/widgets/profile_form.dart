import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/web/web_kit.dart';
import '../../../auth/application/auth_providers.dart';
import '../../application/athlete_providers.dart';

/// Age and a parent's details, asked for until the academy has a number.
class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({
    super.key,
    required this.record,
    required this.onSaved,
    this.gym = false,
  });

  final Json record;

  /// A gym keeps the member's own number and somebody to call.
  final bool gym;
  final VoidCallback onSaved;

  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  late final _age = _start('age');
  late final _parent = _start('parent_name');
  late final _phone = _start('parent_phone');
  bool _busy = false;
  bool _failed = false;

  // What is already known is filled in, so an edit cannot blank it.
  TextEditingController _start(String key) =>
      TextEditingController(text: '${widget.record[key] ?? ''}')
        ..addListener(() => setState(() {}));

  @override
  void dispose() {
    _age.dispose();
    _parent.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final me = ref.read(sessionProvider);
    final id = widget.record['id'];
    if (me == null || id == null) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref.read(athleteRepositoryProvider).saveRecord(
        me.academyId,
        id as Object,
        {
          'age': int.tryParse(_age.text.trim()) ?? widget.record['age'],
          'parent_name': _parent.text.trim(),
          'parent_phone': _phone.text.trim(),
        },
      );
      ref.invalidate(recordProvider(me.athleteName));
      widget.onSaved();
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => WebCard(
    border: Tw.indigo500.withValues(alpha: .3),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Label('Complete Your Profile', colour: Tw.indigo400),
        const SizedBox(height: 4),
        Text(
          widget.gym
              ? 'Add a contact number so your trainer can reach you.'
              : 'Add parent details so your coach can reach them.',
          style: tx(14, Tw.gray400),
        ),
        const SizedBox(height: 16),
        WebInput(
          controller: _age,
          hint: 'Your age',
          keyboard: TextInputType.number,
        ),
        const SizedBox(height: 12),
        WebInput(
          controller: _parent,
          hint: widget.gym ? 'Emergency contact name' : "Parent's name",
          capitals: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        WebInput(
          controller: _phone,
          hint: widget.gym
              ? 'Your phone (10 digits)'
              : 'Parent phone (10 digits)',
          keyboard: TextInputType.phone,
        ),
        if (_failed)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              "That didn't save. Check your connection and try again.",
              style: tx(12, Tw.rose400, weight: bold),
            ),
          ),
        const SizedBox(height: 12),
        WebButton(
          _busy ? 'Saving...' : 'Save Profile →',
          onTap: _phone.text.trim().isEmpty ? null : _save,
          busy: _busy,
          fill: Tw.indigo600,
          size: 14,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ],
    ),
  );
}
