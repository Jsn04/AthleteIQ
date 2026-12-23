import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/score_ring.dart';
import '../../../../core/utils/json.dart';
import 'athlete_card.dart' show PersonRow;

/// The people behind a number on the coach's home.
void showPeople(BuildContext context, String title, List<Json> people) {
  final router = GoRouter.of(context);
  showSheet<void>(
    context,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title, sub: 'Tap a name to open their page.'),
        for (final a in people)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard.inset(
              onTap: () {
                Navigator.of(sheet).pop();
                ScoreRing.opened.value = null;
                router.push(AppRoutes.athlete('${a['name']}'));
              },
              child: PersonRow(
                a,
                sub: '${a['sport'] ?? ''}',
                end: Icon(Icons.chevron_right_rounded, color: Tw.gray500),
              ),
            ),
          ),
      ],
    ),
  );
}
