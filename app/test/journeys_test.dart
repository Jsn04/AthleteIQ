import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/router/app_routes.dart';
import 'package:athleteiq/core/ui/kit.dart';
import 'package:athleteiq/features/checkin/presentation/widgets/rating_page.dart';
import 'package:athleteiq/features/sessions/application/skating_plan.dart';

import 'support/app.dart';
import 'support/fake_api.dart';

void main() {
  setUpAll(loadFonts);

  Future<void> press(
    WidgetTester tester,
    Finder what, [
    int frames = 12,
  ]) async {
    final one = what.hitTestable().last;
    await tester.tap(one);
    await play(tester, frames);
    expect(tester.takeException(), isNull);
  }

  Future<void> bring(WidgetTester tester, Finder what) async {
    // To the middle: the title bar covers what is at the very top.
    Scrollable.ensureVisible(tester.element(what.first), alignment: .5);
    // A section fades in as it comes into view, up to half a second late.
    await play(tester, 14);
  }

  for (final (role, gym, tabs) in [
    ('athlete', false, ['Performance', 'MindLab', 'Profile', 'Today']),
    ('coach', false, ['Athletes', 'Inbox', 'Account', 'Home']),
    ('coach', true, ['Members', 'Inbox', 'Account', 'Home']),
    ('parent', false, ['MindLab', 'Account', 'Today']),
  ]) {
    for (final look in [ThemeMode.dark, ThemeMode.light]) {
      testWidgets('$role${gym ? ' (gym)' : ''} tabs, ${look.name}', (
        tester,
      ) async {
        await openApp(
          tester,
          api: FakeApi(gym: gym),
          stored: signedIn(role, gym: gym),
          look: look,
        );
        for (final t in tabs) {
          await press(tester, find.text(t), 24);
          await shot(tester, 'tab_${role}_${gym}_${t}_${look.name}');
        }
        await closeApp(tester);
      });
    }
  }

  for (final (size, text) in [
    (const Size(360, 740), 1.0),
    (const Size(320, 640), 1.6),
  ]) {
    testWidgets(
      'a speed skating session with sets, reps and rest, text $text',
      (tester) async {
        final api = FakeApi();
        final router = await openApp(
          tester,
          api: api,
          stored: signedIn('coach'),
          size: size,
          text: text,
        );
        router.push(AppRoutes.planner);
        await play(tester, 40);
        await bring(tester, find.text('Speed skating'));
        await press(tester, find.text('Speed skating'));
        expect(find.text('Match Prep'), findsNothing);
        await bring(tester, find.text('Starts'));
        await press(tester, find.text('Starts'));
        await shot(tester, 'skating_planner_$text');
        await press(tester, find.text('Build the plan'), 40);

        final asked = api.sent.last.body as Map;
        expect(asked['coach_input'], {
          'speed_skating': {
            'parts': ['stride', 'start'],
            'add': ['sprint', 'pace', 'game'],
            'level': 'beginner',
          },
          'duration': 60,
          'specific_area': null,
          'match_proximity': 'no_match',
        });
        expect(find.text('Start session'), findsOneWidget);
        await bring(tester, find.text('Loop behind'));
        await press(tester, find.text('Loop behind'));
        expect(find.text('Watch in 3D'), findsOneWidget);
        await bring(tester, find.text('Swap drill'));
        await shot(tester, 'skating_plan_$text');
        await press(tester, find.text('Swap drill'), 20);
        final swap = api.sent.last.body as Map;
        expect(swap['lesson'], 'dloop');
        expect(swap['used'], containsAll(['dloop', 'halflap']));
        expect(find.text('Swapped in'), findsOneWidget);
        // A game opens with its rules, and another one is a tap away.
        final game = [
          for (final d in planDrills(skatingPlan))
            if (isGame(d.drill)) d.drill,
        ].single;
        await bring(tester, find.text('${game['name']}'));
        await press(tester, find.text('${game['name']}'));
        expect(find.text('${game['setup']}'), findsOneWidget);
        await bring(tester, find.text('Another game'));
        await shot(tester, 'skating_game_$text');
        await closeApp(tester);
      },
    );

    testWidgets('a whole week of skating, run and kept, text $text', (
      tester,
    ) async {
      final api = FakeApi();
      final router = await openApp(
        tester,
        api: api,
        stored: signedIn('coach'),
        size: size,
        text: text,
      );
      router.push(AppRoutes.planner);
      await play(tester, 40);
      Future<void> tap(Finder what) async {
        await bring(tester, what);
        await press(tester, what);
      }

      await tap(find.text('Speed skating'));
      await tap(find.text('Off skates'));
      expect(find.text('Drills for'), findsNothing);
      await tap(find.text('Whole week'));
      await tap(find.text('Leading and pacing'));
      // A third off-skate day takes the place of the first.
      await tap(find.text('Thu').at(1));
      await tap(find.text('Sun').at(2));
      await shot(tester, 'skating_week_form_$text');
      await press(tester, find.text('Build the week'), 40);
      expect((api.sent.last.body as Map)['coach_input'], {
        'parts': ['stride'],
        'add': ['sprint', 'game'],
        'level': 'beginner',
        'duration': 60,
        'skate_days': [0, 2, 4],
        'off_days': [3, 5],
        'race_day': 6,
      });
      await shot(tester, 'skating_week_$text');
      await tap(find.text('Tuesday'));
      await bring(tester, find.textContaining('Rest is part of training'));
      await tap(find.text('Wednesday').first);

      await tap(find.text('Start session'));
      await play(tester, 20);
      await press(tester, find.text('Next drill'));
      await bring(tester, find.text('Set 1 of 4'));
      await tap(find.text('Start'));
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Pause'), findsOneWidget);
      await shot(tester, 'skating_run_$text');
      // The clock runs out, and the rest starts by itself.
      await tester.pump(const Duration(seconds: 30));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Rest'), findsOneWidget);
      await tap(find.text('Skip rest'));
      await bring(tester, find.text('Set 2 of 4'));
      while (find.text('Finish').evaluate().isEmpty) {
        await press(tester, find.text('Next drill'));
      }
      await press(tester, find.text('Finish'), 20);
      expect(find.text('Week PDF'), findsOneWidget);

      // It is still there after leaving the page.
      router.pop();
      await play(tester, 20);
      router.push(AppRoutes.planner);
      await play(tester, 40);
      expect(find.text('Week PDF'), findsOneWidget);
      await press(tester, find.text('New plan'), 20);
      expect(find.text('Week PDF'), findsNothing);
      await closeApp(tester);
    });
  }

  testWidgets('a daily check-in, from the first question to sent', (
    tester,
  ) async {
    final api = FakeApi();
    await openApp(tester, api: api, stored: signedIn('athlete'));
    await press(tester, find.text('Check in now'), 20);

    for (var i = 0; i < 4; i++) {
      // Nothing is sent for a question nobody answered.
      await press(tester, find.text('Next'), 8);
      expect(find.byType(RatingSlider), findsWidgets);
      final slider = tester.getRect(find.byType(RatingSlider).hitTestable());
      await tester.tapAt(slider.centerRight - const Offset(60, 0));
      await play(tester, 8);
      if (i == 0) await shot(tester, 'checkin_rated');
      await press(tester, find.text('Next'), 16);
    }
    await shot(tester, 'checkin_review');
    await press(tester, find.textContaining('Send'), 40);
    await shot(tester, 'checkin_done');
    final sent = api.sent.where(
      (r) => r.method == 'POST' && r.path == '/wellness',
    );
    expect(sent, hasLength(1));
    final body = sent.single.body! as Map;
    for (final k in ['energy', 'sleep', 'soreness', 'mood']) {
      expect(body[k], inInclusiveRange(1, 10), reason: k);
    }
    await closeApp(tester);
  });

  testWidgets('an academy signs in with its name', (tester) async {
    final api = FakeApi();
    final router = await openApp(tester, api: api);
    await press(tester, find.text('Sign in'), 16);
    expect(find.text('Email or academy name'), findsOneWidget);
    await shot(tester, 'sign_in');
    final boxes = find.byType(TextField).hitTestable();
    await tester.enterText(boxes.at(0), ' Test Academy ');
    await tester.enterText(boxes.at(1), 'test-only-pass');
    await press(tester, find.text('Sign in'), 30);
    final sent = api.sent.where((r) => r.path == '/auth/academy-login').single;
    expect(sent.body, containsPair('email', 'Test Academy'));
    expect(router.state.uri.toString(), AppRoutes.role);
    await closeApp(tester);
  });

  for (final (name, look, size, text) in [
    ('dark', ThemeMode.dark, const Size(360, 740), 1.0),
    ('light', ThemeMode.light, const Size(360, 740), 1.0),
    ('small', ThemeMode.dark, const Size(320, 600), 1.4),
  ]) {
    testWidgets('setting up an academy, $name', (tester) async {
      final api = FakeApi();
      await openApp(tester, api: api, look: look, size: size, text: text);
      await shot(tester, 'front_$name');
      await press(tester, find.text('Set up a new academy'), 16);
      await shot(tester, 'academy_$name');
      await press(tester, find.text('Sign in'), 12);
      await shot(tester, 'sign_in_$name');
      // The keyboard, open.
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await play(tester, 8);
      expect(tester.takeException(), isNull);
      await shot(tester, 'sign_in_${name}_typing');
      tester.view.resetViewInsets();
      await play(tester, 4);
      await bring(tester, find.text('Sign in'));
      await press(tester, find.text('Sign in'), 12);
      expect(api.sent.where((r) => r.method == 'POST'), isEmpty);
      await closeApp(tester);
    });
  }

  testWidgets('a new athlete makes a profile', (tester) async {
    final api = FakeApi();
    final router = await openApp(tester, api: api, stored: signedIn('none'));
    await bring(tester, find.text('New here? Create your profile'));
    await press(tester, find.text('New here? Create your profile'), 20);
    expect(router.state.uri.toString(), AppRoutes.join);

    // Cannot go on without a name and a date of birth.
    await press(tester, find.text('Continue'));
    expect(find.text('Enter your first and last name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Meera  Joshi');
    await bring(tester, find.text('Choose a date'));
    await press(tester, find.text('Choose a date'));
    await press(tester, find.text('OK'));
    await press(tester, find.text('Continue'), 16);
    expect(find.text('2 of 4'), findsOneWidget);
    expect(find.text('Position or event'), findsOneWidget);
    expect(find.text('Level'), findsNothing);
    await shot(tester, 'join_2');

    await press(tester, find.text('Continue'));
    expect(find.text('Pick your sport.'), findsOneWidget);
    await bring(tester, find.text('Badminton'));
    await press(tester, find.text('Badminton'));
    await press(tester, find.text('Continue'), 16);
    await shot(tester, 'join_3');
    expect(find.text('3 of 4'), findsOneWidget);

    // Fifteen, so a parent is needed.
    Finder field(String label) => find.descendant(
      of: find.widgetWithText(AppInput, label).first,
      matching: find.byType(TextField),
    );
    await press(tester, find.text('Continue'));
    expect(find.text("Enter a parent's name."), findsOneWidget);
    await tester.enterText(field('Name'), 'Anil Joshi');
    await tester.enterText(field('Phone'), '98765 43210');
    await press(tester, find.text('Continue'), 16);
    expect(find.text('4 of 4'), findsOneWidget);

    await tester.enterText(find.byType(TextField).hitTestable().first, 'short');
    await press(tester, find.text('Create profile'));
    expect(find.text('At least 8 characters.'), findsOneWidget);
    for (final i in [0, 1]) {
      await tester.enterText(
        find.byType(TextField).hitTestable().at(i),
        'test-only-pass',
      );
    }
    await play(tester, 4);
    expect(find.text('At least 8 characters.'), findsNothing);
    await shot(tester, 'join_4');
    await press(tester, find.text('Create profile'), 30);
    await shot(tester, 'join_done');
    expect(find.textContaining("You're in"), findsOneWidget);

    final sent = api.sent.where((r) => r.path == '/athletes/join').single;
    expect(sent.body, containsPair('name', 'Meera Joshi'));
    expect(sent.body, containsPair('sport', 'Badminton'));
    expect(sent.body, containsPair('parent_name', 'Anil Joshi'));

    await press(tester, find.text('Start training'), 30);
    expect(router.state.uri.toString(), AppRoutes.home);
    expect(find.textContaining('Meera'), findsWidgets);
    await closeApp(tester);
  });

  testWidgets('the look switches at once and is remembered', (tester) async {
    await openApp(tester, api: FakeApi(), stored: signedIn('none'));
    expect(Look.isDark, isTrue);
    await press(tester, find.byIcon(Icons.light_mode_rounded));
    expect(Look.isDark, isFalse);
    final page = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(page.backgroundColor, Look.light.page);
    await closeApp(tester);
  });

  testWidgets('the welcome page goes through its mornings', (tester) async {
    await openApp(tester, api: FakeApi());
    for (final (i, word) in [
      'Good to go',
      'Go a little easier',
      'Rest today',
    ].indexed) {
      for (var k = 0; k < 40 && find.text(word).evaluate().isEmpty; k++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text(word), findsOneWidget);
      for (var k = 0; k < 8; k++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await shot(tester, 'morning_$i');
    }
    await press(tester, find.text('Sign in'), 12);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 800));
      await shot(tester, 'beat_$i');
    }
    await closeApp(tester);
  });

  for (final (name, look, size, text) in [
    ('dark', ThemeMode.dark, const Size(411, 914), 1.0),
    ('light', ThemeMode.light, const Size(360, 740), 1.0),
    ('small', ThemeMode.dark, const Size(320, 600), 1.4),
  ]) {
    testWidgets('who is here, $name', (tester) async {
      final router = await openApp(
        tester,
        api: FakeApi(),
        stored: signedIn('none'),
        look: look,
        size: size,
        text: text,
      );
      await play(tester, 30);
      expect(tester.takeException(), isNull);
      expect(find.text('Checked in today'), findsOneWidget);
      await shot(tester, 'who_$name');
      for (var i = 0; i < 3; i++) {
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -500),
        );
        await play(tester, 8);
      }
      await shot(tester, 'who_${name}_end');
      await press(tester, find.text('Switch academy'), 12);
      expect(find.text('Switch academy?'), findsOneWidget);
      await press(tester, find.text('Switch'), 20);
      expect(router.state.uri.toString(), AppRoutes.landing);
      await closeApp(tester);
    });
  }

  for (final look in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('advice is there to read, ${look.name}', (tester) async {
      const size = Size(411, 1500);
      await openApp(
        tester,
        api: FakeApi(),
        stored: signedIn('athlete'),
        look: look,
        size: size,
      );
      expect(
        find.text('You slept 4/10 and your legs are sore at 7/10.'),
        findsOneWidget,
      );
      expect(
        find.text('Do only light skating today and go to bed early.'),
        findsOneWidget,
      );
      await shot(tester, 'advice_athlete_${look.name}');
      await closeApp(tester);

      final router = await openApp(
        tester,
        api: FakeApi(),
        stored: signedIn('coach'),
        look: look,
        size: size,
      );
      router.push(AppRoutes.athlete('Bilal Khan'));
      await play(tester, 30);
      expect(
        find.text('Sleep was 4/10, which is lower than usual.'),
        findsOneWidget,
      );
      expect(
        find.text('Keep this session short and skip the sprints.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Training load'), findsWidgets);
      expect(
        find.text('About 20% more training than usual this week.'),
        findsOneWidget,
      );
      expect(find.text('Few warning signs right now.'), findsOneWidget);
      await shot(tester, 'advice_coach_${look.name}');
      await tester.ensureVisible(find.text('Details'));
      await play(tester, 6);
      await tester.tap(find.text('Details'));
      await play(tester, 12);
      expect(
        find.text('Their sleep is much lower than it usually is.'),
        findsOneWidget,
      );
      await tester.drag(
        find.byType(CustomScrollView).hitTestable().first,
        const Offset(0, -500),
      );
      await play(tester, 14);
      await shot(tester, 'meaning_details_${look.name}');
      await tester.drag(
        find.byType(CustomScrollView).hitTestable().first,
        const Offset(0, 3000),
      );
      await play(tester, 10);
      await tester.tap(find.text('History'));
      await play(tester, 24);
      await shot(tester, 'meaning_history_${look.name}');
      await closeApp(tester);
    });
  }

  testWidgets('each person has their own way in', (tester) async {
    await openApp(tester, api: FakeApi(), stored: signedIn('none'));
    for (final (card, name) in [
      ("I'm an athlete", 'athlete'),
      ('Coach', 'coach'),
      ('Parent', 'parent'),
    ]) {
      await press(tester, find.text(card), 16);
      expect(find.byType(AppInput), findsWidgets);
      await shot(tester, 'role_$name');
      await press(tester, find.bySemanticsLabel('Close'), 12);
    }
    await closeApp(tester);
  });

  testWidgets('quick actions open their sheets', (tester) async {
    final api = FakeApi();
    await openApp(tester, api: api, stored: signedIn('coach'));
    await press(tester, find.byIcon(Icons.add_rounded), 14);
    expect(find.text('Quick actions'), findsOneWidget);
    await shot(tester, 'quick_actions');
    await press(tester, find.text('Add athlete'), 16);
    expect(find.byType(AppInput), findsWidgets);
    await shot(tester, 'add_athlete');
    await closeApp(tester);
  });

  testWidgets('a coach works through one athlete', (tester) async {
    final router = await openApp(
      tester,
      api: FakeApi(),
      stored: signedIn('coach'),
    );
    router.push(AppRoutes.athlete('Bilal Khan'));
    await play(tester);
    for (final part in ['Performance', 'History', 'Injuries', 'Now']) {
      await press(tester, find.text(part), 16);
      await shot(tester, 'athlete_$part');
    }
    await press(tester, find.text('Log injury'), 16);
    await shot(tester, 'log_injury');
    await press(tester, find.bySemanticsLabel('Close'), 12);
    await press(tester, find.text('Weekly report'), 40);
    await shot(tester, 'weekly_report');
    await closeApp(tester);
  });

  testWidgets('Pacer opens from the corner and answers', (tester) async {
    await openApp(tester, api: FakeApi(), stored: signedIn('athlete'));
    await press(tester, find.bySemanticsLabel('Ask Pacer'), 16);
    await shot(tester, 'pacer');
    expect(find.byType(TextField), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a coach finds the medical notes and who to call', (
    tester,
  ) async {
    final router = await openApp(
      tester,
      api: FakeApi(),
      stored: signedIn('coach'),
    );
    router.push(AppRoutes.athlete('Bilal Khan'));
    await play(tester);
    await bring(tester, find.textContaining('Asthma'));
    expect(find.textContaining('Asthma'), findsOneWidget);
    await play(tester, 20);
    await shot(tester, 'coach_medical');
    await bring(tester, find.textContaining('+91 91234 56780'));
    expect(find.textContaining('Sana Khan'), findsOneWidget);
    expect(find.textContaining('Parent of Bilal Khan'), findsOneWidget);
    await play(tester, 20);
    await shot(tester, 'coach_contacts');
    await closeApp(tester);
  });

  testWidgets('an athlete changes their password', (tester) async {
    final api = FakeApi();
    await openApp(tester, api: api, stored: signedIn('athlete'));
    await press(tester, find.text('Profile'), 30);
    await bring(tester, find.text('Change password'));
    await press(tester, find.text('Change password'), 16);
    Finder box(int i) => find.byType(TextField).hitTestable().at(i);
    Iterable<Object?> asked() =>
        api.sent.where((r) => r.path == '/auth/athlete-password');

    await press(tester, find.text('Save new password'));
    expect(find.text('Enter your current password.'), findsOneWidget);
    await tester.enterText(box(0), 'not-my-pass');
    await tester.enterText(box(1), 'new-test-pass');
    await tester.enterText(box(2), 'new-test-past');
    await press(tester, find.text('Save new password'));
    expect(find.text('The two passwords are different.'), findsOneWidget);
    expect(asked(), isEmpty);

    await tester.enterText(box(2), 'new-test-pass');
    await press(tester, find.text('Save new password'), 16);
    expect(find.text("Your current password isn't right."), findsOneWidget);
    await shot(tester, 'password_wrong');

    await tester.enterText(box(0), 'old-test-pass');
    await press(tester, find.text('Save new password'), 30);
    expect(find.textContaining('Password changed.'), findsOneWidget);
    expect(asked(), hasLength(2));
    await shot(tester, 'password_done');
    await closeApp(tester);
  });

  testWidgets('a coach is told what alerts are for, once', (tester) async {
    final push = FakePush();
    await openApp(
      tester,
      api: FakeApi(),
      stored: signedIn('coach'),
      push: push,
    );
    expect(find.textContaining('Nothing else.'), findsOneWidget);
    expect(push.asked, 0);
    await shot(tester, 'push_why');
    await press(tester, find.text('Turn on notifications').last, 20);
    expect(push.asked, 1);
    expect(find.textContaining('Nothing else.'), findsNothing);
    await press(tester, find.text('Account'), 20);
    await bring(tester, find.text('Phone alerts'));
    expect(find.text('On'), findsOneWidget);
    await play(tester, 20);
    await shot(tester, 'push_on');
    // From here the phone's own settings turn them off.
    await press(tester, find.text('Phone alerts'));
    expect(push.settings, 1);
    await closeApp(tester);
  });

  testWidgets('not now is respected, and Account can still turn them on', (
    tester,
  ) async {
    final push = FakePush(says: false);
    await openApp(
      tester,
      api: FakeApi(),
      stored: signedIn('coach'),
      push: push,
    );
    await press(tester, find.text('Not now'), 20);
    expect(push.asked, 0);
    await press(tester, find.text('Account'), 20);
    await bring(tester, find.text('Turn on'));
    await play(tester, 20);
    await shot(tester, 'push_off');
    await press(tester, find.text('Turn on'), 20);
    expect(find.text('Notifications are off'), findsOneWidget);
    await shot(tester, 'push_blocked');
    await press(tester, find.text('Open settings'), 20);
    expect((push.asked, push.settings), (1, 1));

    // Allowed in the settings, then back to the app.
    push.allowed = true;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await play(tester, 10);
    expect(find.text('On'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a phone that did not connect says so and tries again', (
    tester,
  ) async {
    final push = FakePush(allowed: true, connects: false);
    await openApp(
      tester,
      api: FakeApi(),
      stored: signedIn('coach'),
      push: push,
    );
    expect(find.textContaining('Nothing else.'), findsNothing);
    await press(tester, find.text('Account'), 20);
    await bring(tester, find.text('Try again'));
    push.connects = true;
    await press(tester, find.text('Try again'), 10);
    expect(find.text('On'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('an athlete is told what theirs are for, and is reminded', (
    tester,
  ) async {
    final push = FakePush();
    await openApp(
      tester,
      api: FakeApi(),
      stored: signedIn('athlete'),
      push: push,
    );
    expect(
      find.textContaining('tell you when your coach writes'),
      findsOneWidget,
    );
    await shot(tester, 'push_why_athlete');
    // Nothing is set until they say yes.
    expect(push.reminders, isNull);
    await press(tester, find.text('Turn on notifications').last, 20);
    expect(push.asked, 1);
    await play(tester, 10);
    // Two hours before the 6:30 the server says, not the time this phone kept.
    expect(push.reminders, isNotEmpty);
    expect({for (final t in push.reminders!) (t.hour, t.minute)}, {(16, 30)});
    expect(
      {for (final t in push.reminders!) t.day}.length,
      push.reminders!.length,
    );

    await press(tester, find.text('Profile'), 20);
    await bring(tester, find.text('Check-in reminder'));
    expect(find.text('4:30 PM'), findsOneWidget);
    await play(tester, 20);
    await shot(tester, 'reminder_row');
    await press(tester, find.text('Check-in reminder'), 20);
    await shot(tester, 'reminder_sheet');
    await press(tester, find.text('No reminder'), 10);
    expect(push.reminders, isEmpty);
    await press(tester, find.text('Before training'), 10);
    expect(push.reminders, isNotEmpty);
    await press(tester, find.text('Done'), 20);
    await closeApp(tester);
  });

  testWidgets('a parent is asked nothing and gets no reminder', (tester) async {
    final push = FakePush();
    await openApp(
      tester,
      api: FakeApi(),
      stored: signedIn('parent'),
      push: push,
    );
    expect(find.text('Turn on notifications'), findsNothing);
    expect(push.reminders ?? const [], isEmpty);
    await closeApp(tester);
  });

  testWidgets('a coach signs in on the server and chooses a password', (
    tester,
  ) async {
    final api = FakeApi();
    await openApp(tester, api: api, stored: signedIn('none'));
    await press(tester, find.text('Coach'), 20);
    // The first password is not told to somebody who just opens the app.
    expect(find.textContaining('first coach password'), findsNothing);
    final box = find.byType(TextField).hitTestable().first;
    await tester.enterText(box, 'not-my-pass');
    await press(tester, find.text('Sign in').last, 20);
    expect(
      find.textContaining("That isn't the coach password"),
      findsOneWidget,
    );
    await tester.enterText(box, ' old-test-pass ');
    await press(tester, find.text('Sign in').last, 40);
    expect(api.sent.lastWhere((r) => r.path == '/auth/coach-login').body, {
      'academy_id': 'a1',
      'password': 'old-test-pass',
    });
    await play(tester, 30);
    expect(find.text('Choose your own password'), findsOneWidget);
    await shot(tester, 'coach_first_password');
    await press(tester, find.text('Choose your own password'), 20);
    expect(
      find.textContaining('switches off the first passwords'),
      findsOneWidget,
    );
    final boxes = find.byType(TextField).hitTestable();
    await tester.enterText(boxes.at(0), 'old-test-pass');
    await tester.enterText(boxes.at(1), 'new-test-pass');
    await tester.enterText(boxes.at(2), 'new-test-pass');
    await shot(tester, 'coach_change_password');
    await bring(tester, find.text('Save new password'));
    await press(tester, find.text('Save new password'), 30);
    expect(api.sent.lastWhere((r) => r.path == '/auth/coach-password').body, {
      'academy_id': 'a1',
      'coach_sport': '',
      'current_password': 'old-test-pass',
      'new_password': 'new-test-pass',
    });
    await press(tester, find.text('OK'), 20);
    expect(find.text('Choose your own password'), findsNothing);
    await closeApp(tester);
  });

  testWidgets("the head coach sets a sport coach's password", (tester) async {
    final api = FakeApi();
    await openApp(tester, api: api, stored: signedIn('coach'));
    await press(tester, find.text('Account'), 20);
    await bring(tester, find.text('Sport coaches'));
    await play(tester, 20);
    await shot(tester, 'coach_account');
    await press(tester, find.text('Sport coaches'), 20);
    await press(tester, find.text('Skating coach'), 30);
    expect(find.text('Your own password'), findsOneWidget);
    final boxes = find.byType(TextField).hitTestable();
    await tester.enterText(boxes.at(0), 'old-test-pass');
    await tester.enterText(boxes.at(1), 'blue-cones-88');
    await tester.enterText(boxes.at(2), 'blue-cones-88');
    await bring(tester, find.text('Save new password'));
    await press(tester, find.text('Save new password'), 30);
    expect(
      api.sent.lastWhere((r) => r.path == '/auth/coach-password').body,
      containsPair('coach_sport', 'Skating'),
    );
    expect(find.textContaining('Skating coach password saved'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a coach of one sport only has their own password to change', (
    tester,
  ) async {
    await openApp(
      tester,
      api: FakeApi(),
      stored: {...signedIn('coach'), 'coach_sport': 'Skating'},
    );
    await press(tester, find.text('Account'), 20);
    await bring(tester, find.text('Change password'));
    expect(find.text('Sport coaches'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('a coach resets a forgotten password', (tester) async {
    final api = FakeApi();
    final router = await openApp(tester, api: api, stored: signedIn('coach'));
    router.push(AppRoutes.athlete('Bilal Khan'));
    await play(tester);
    await bring(tester, find.text('Reset password'));
    await play(tester, 16);
    await shot(tester, 'reset_row');
    await press(tester, find.text('Reset password'), 16);
    Iterable<Object?> asked() =>
        api.sent.where((r) => r.path == '/auth/athlete-reset');

    await press(tester, find.text('Give a new password'));
    expect(find.text("Enter your academy's password."), findsOneWidget);
    expect(asked(), isEmpty);
    final box = find.byType(TextField).hitTestable().first;
    await tester.enterText(box, 'a-guess');
    await press(tester, find.text('Give a new password'), 16);
    expect(find.text("That isn't the academy's password."), findsOneWidget);
    await shot(tester, 'reset_ask');
    await tester.enterText(box, 'academy-pass');
    await press(tester, find.text('Give a new password'), 16);
    expect(find.text('kfu7-m3xq'), findsOneWidget);
    expect(asked(), hasLength(2));
    await shot(tester, 'reset_done');
    await press(tester, find.text('Done'), 16);
    expect(find.text('kfu7-m3xq'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('a coach sees who is improving and adds a result', (
    tester,
  ) async {
    final api = FakeApi();
    final router = await openApp(tester, api: api, stored: signedIn('coach'));
    router.push(AppRoutes.athlete('Bilal Khan'));
    await play(tester);
    await bring(tester, find.text('Performance'));
    await press(tester, find.text('Performance'), 20);
    await play(tester, 30);
    await shot(tester, 'picture');
    expect(find.text('Slipping, and worn out'), findsOneWidget);
    expect(find.text('5 of the last 5 notes are worrying.'), findsOneWidget);
    await bring(tester, find.text('6.9% faster'));
    expect(find.text('From 52.1 sec to 48.5 sec'), findsOneWidget);
    await play(tester, 20);
    await shot(tester, 'perf_coach');
    await bring(tester, find.text('Squat'));
    await press(tester, find.text('Squat'), 16);
    expect(find.text('11.1% lower'), findsOneWidget);
    // Results are added while logging a session, not here.
    expect(find.text('Add result'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('a note and a result are kept with the session', (tester) async {
    final api = FakeApi();
    final router = await openApp(tester, api: api, stored: signedIn('coach'));
    router.push(AppRoutes.athlete('Bilal Khan'));
    await play(tester);
    await bring(tester, find.text('Log session'));
    await press(tester, find.text('Log session'), 16);
    await press(tester, find.text('Next'), 16);
    await tester.enterText(
      find.byType(TextField).hitTestable().first,
      'Held form well',
    );
    await play(tester, 8);
    await shot(tester, 'perf_rate');
    await bring(tester, find.text('Add a time, weight or distance'));
    await press(tester, find.text('Add a time, weight or distance'), 12);
    await tester.enterText(find.byType(TextField).at(1), ' 500  m ');
    await tester.enterText(find.byType(TextField).at(2), 'fast');
    await bring(tester, find.text('Review'));
    await press(tester, find.text('Review'), 16);
    expect(find.text('Enter a number.'), findsOneWidget);
    await shot(tester, 'perf_result');
    await tester.enterText(find.byType(TextField).at(2), '1:05.3');
    await bring(tester, find.text('Review'));
    await press(tester, find.text('Review'), 16);
    expect(find.text('500 m: 1:05.3  ·  Held form well'), findsOneWidget);
    await press(tester, find.text('Save session'), 20);
    final body =
        api.sent
                .singleWhere((r) => r.path == '/wellness/bulk-training-log')
                .body!
            as Map;
    final log = (body['logs'] as List).single as Map;
    expect(log['coach_notes'], 'Held form well');
    expect(log['result'], {'metric': '500 m', 'value': 65.3, 'unit': 'sec'});
    await play(tester, 40);
    await closeApp(tester);
  });

  testWidgets('an athlete sees their own results, with nothing to add', (
    tester,
  ) async {
    await openApp(tester, api: FakeApi(), stored: signedIn('athlete'));
    await press(tester, find.text('Performance'), 20);
    await shot(tester, 'progress_top');
    // The numbers, then the advice, then everything over time.
    double top(String text) => tester.getTopLeft(find.text(text).first).dy;
    expect(top('Injury risk'), lessThan(top('What we noticed')));
    expect(top('What we noticed'), lessThan(top('What to do today')));
    expect(top('What to do today'), lessThan(top('Performance management')));
    expect(top('Performance management'), lessThan(top('7 days')));
    expect(top('7 days'), lessThan(top('Recent check-ins')));
    await bring(tester, find.text('6.9% faster'));
    await play(tester, 20);
    await shot(tester, 'perf_athlete');
    expect(find.text('Add result'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('an athlete changes their name and stays signed in', (
    tester,
  ) async {
    final api = FakeApi();
    final router = await openApp(tester, api: api, stored: signedIn('athlete'));
    router.push(AppRoutes.editProfile);
    await play(tester, 16);
    final name = find.byType(TextField).first;
    await tester.enterText(name, ' ');
    await press(tester, find.text('Save changes'), 12);
    expect(find.text('Enter your name.'), findsWidgets);
    await tester.enterText(name, '  Bilal   Ahmed Khan ');
    await shot(tester, 'edit_name');
    await press(tester, find.text('Save changes'), 20);
    final sent = api.sent.where((r) => r.method == 'PATCH').single;
    expect(sent.body, containsPair('name', 'Bilal Ahmed Khan'));
    await play(tester, 10);
    // From now on everything is asked for under the new name.
    expect(
      api.sent.any((r) => r.path == '/wellness/history/Bilal Ahmed Khan'),
      isTrue,
    );
    await closeApp(tester);
  });

  testWidgets('a report can be read before the week is over', (tester) async {
    final api = FakeApi()..midWeek = true;
    final router = await openApp(tester, api: api, stored: signedIn('coach'));
    router.push(AppRoutes.athlete('Bilal Khan'));
    await play(tester);
    await bring(tester, find.text('Weekly report'));
    await press(tester, find.text('Weekly report'), 30);
    await bring(tester, find.text('See the week so far'));
    await shot(tester, 'report_wait');
    await press(tester, find.text('See the week so far'), 30);
    expect(find.textContaining('Day 4 of 7'), findsWidgets);
    await shot(tester, 'report_so_far');
    expect(find.text('Save note'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('a coach sees how the whole team is doing', (tester) async {
    final api = FakeApi();
    await openApp(tester, api: api, stored: signedIn('coach'));
    await tester.scrollUntilVisible(
      find.text('Performance management'),
      250,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await play(tester, 20);
    await shot(tester, 'team_home');
    await press(tester, find.text('Performance management'), 30);
    expect(find.text('Performance Management'), findsWidgets);
    await shot(tester, 'team_page');
    double top(String text) => tester.getTopLeft(find.text(text).last).dy;
    expect(top('500 m: 4.9% slower.'), lessThan(top('500 m: 7% faster.')));

    expect(find.text('Time the squad'), findsNothing);
    await closeApp(tester);
  });
}
