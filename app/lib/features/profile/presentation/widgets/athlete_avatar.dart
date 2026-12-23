import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/kit.dart';
import '../../../../core/utils/json.dart';
import '../../application/profile_providers.dart';

/// An athlete's own photo once it is in, and their initials until then.
class AthleteAvatar extends ConsumerWidget {
  const AthleteAvatar(
    this.athlete, {
    super.key,
    this.name,
    this.size = 44,
    this.colour = Tw.indigo500,
  });

  final Json? athlete;

  /// For when the record itself has not arrived.
  final String? name;
  final double size;
  final Color colour;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = photoKey(athlete);
    return Avatar(
      '${athlete?['name'] ?? name ?? ''}',
      photo: key == null ? null : ref.watch(photoProvider(key)).value,
      size: size,
      colour: colour,
    );
  }
}
