import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/utils/whatsapp.dart';
import '../../../auth/application/auth_providers.dart';
import '../../../profile/data/athlete_profile.dart';

/// What the athlete wants their coach to know, where it can't be missed.
/// Takes no room when there is nothing.
class MedicalNote extends StatelessWidget {
  const MedicalNote(this.record, {super.key});

  final Json record;

  @override
  Widget build(BuildContext context) {
    final note = AthleteProfile.of(record).medicalNotes;
    if (note.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        colour: Tw.amber400.withValues(alpha: .12),
        border: Tw.amber400.withValues(alpha: .35),
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.medical_information_outlined,
              size: 22,
              color: Tw.amber400,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Medical notes',
                    style: tx(13, Tw.amber400, weight: semibold),
                  ),
                  const Gap(2),
                  Text(note, style: tx(15.5, Tw.ink, height: 1.45)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Who to call about an athlete. A record that did not load says so, and
/// never reads as "nothing added".
class ContactsCard extends StatelessWidget {
  const ContactsCard({
    super.key,
    required this.name,
    required this.gym,
    required this.record,
    required this.onRetry,
  });

  final String name;
  final bool gym;
  final AsyncValue<Json?> record;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final row = record.value;
    if (row == null) {
      return record.isLoading
          ? const Shimmer(height: 120, radius: 22)
          : Group(
              title: 'Contacts',
              children: [
                RowTile(
                  "Medical notes and contacts didn't load",
                  trailing: Text(
                    'Try again',
                    style: tx(14, Tw.indigo400, weight: semibold),
                  ),
                  onTap: onRetry,
                ),
              ],
            );
    }
    final p = AthleteProfile.of(row);
    // Gym members who joined before profiles have their emergency contact in
    // the parent fields.
    final older =
        gym &&
        !p.isMinor &&
        p.emergencyName.isEmpty &&
        p.emergencyPhone.isEmpty;
    return Group(
      title: 'Contacts',
      children: [
        _person(
          context,
          'In an emergency',
          older ? p.parentName : p.emergencyName,
          older ? p.parentPhone : p.emergencyPhone,
        ),
        if (!older &&
            (!gym || p.parentName.isNotEmpty || p.parentPhone.isNotEmpty))
          _person(context, 'Parent', p.parentName, p.parentPhone),
        _person(context, "${Fmt.firstName(name)}'s phone", '', p.phone),
        if (p.medicalNotes.isEmpty)
          const RowTile('Medical notes', value: 'Not added yet'),
      ],
    );
  }

  Widget _person(
    BuildContext context,
    String label,
    String who,
    String phone,
  ) => RowTile(
    label,
    value: who.isEmpty && phone.isEmpty
        ? 'Not added yet'
        : [who, phone].where((s) => s.isNotEmpty).join('\n'),
    trailing: phone.isEmpty
        ? null
        : Icon(Icons.call_rounded, size: 20, color: Tw.emerald400),
    onTap: phone.isEmpty ? null : () => _call(context, phone),
  );

  /// Opens the dialler with the number in it. Nobody is called until the
  /// coach presses the button there.
  Future<void> _call(BuildContext context, String phone) async {
    final number = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final ok = await launchUrl(Uri(scheme: 'tel', path: number))
        .catchError((_) => false);
    if (!ok && context.mounted) {
      await say(context, "The dialler didn't open. The number is $phone.");
    }
  }
}

/// The code that opens one athlete's page for their parents, ready to send.
final parentCodeProvider = FutureProvider.autoDispose.family<String, Object>(
  (ref, id) => ref.watch(authRepositoryProvider).parentCode(id),
);

class ParentCodeCard extends ConsumerWidget {
  const ParentCodeCard(this.record, {super.key});

  final Json record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = record['id'] as Object?;
    if (id == null) return const SizedBox.shrink();
    final name = '${record['name'] ?? ''}', first = Fmt.firstName(name);
    final code = ref.watch(parentCodeProvider(id));
    final academy = ref.watch(sessionProvider.select((s) => s?.academyId));
    final nice = switch (code.value) {
      final c? when c.length == 6 => '${c.substring(0, 3)} ${c.substring(3)}',
      _ => '',
    };
    return Group(
      title: 'Parent code',
      children: [
        RowTile(
          nice.isNotEmpty
              ? nice
              : code.isLoading
              ? 'Loading'
              : "The code didn't load",
          value: "Opens only $first's page. Give it to their parents.",
          trailing: Text(
            nice.isEmpty ? 'Try again' : 'Send',
            style: tx(14, Tw.indigo400, weight: semibold),
          ),
          onTap: nice.isEmpty
              ? () => ref.invalidate(parentCodeProvider(id))
              : () => openWhatsApp(
                  "Hello! You can follow $first's training, how they feel and "
                  'the weekly report here:\n'
                  'https://athleteiqhq.com/family/$academy\n\n'
                  "Type $first's full name ($name) and this code: $nice\n\n"
                  "The code opens only $first's page, so please keep it to "
                  'yourself.',
                  phone: record['parent_phone'],
                ),
        ),
      ],
    );
  }
}
