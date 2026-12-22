import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:photalchemy/app/app.dart';

Finder _startingCharacterOptions() => find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key as ValueKey<String>).value.startsWith('team_start_with_'),
    );

Future<void> _chooseFirstStartingCharacter(WidgetTester tester) async {
  expect(find.text('CHOOSE STARTING CHARACTER'), findsOneWidget);
  await tester.tap(_startingCharacterOptions().first);
  await tester.pumpAndSettle();
}

Future<void> _playBattleTurn(WidgetTester tester) async {
  for (final skillKey in [
    'battle_skill_attack',
    'battle_skill_defend',
    'battle_skill_special',
  ]) {
    final skillFinder = find.byKey(Key(skillKey));
    final tapTarget = find.descendant(
      of: skillFinder,
      matching: find.byType(InkWell),
    ).first;
    if (tester.widget<InkWell>(tapTarget).onTap != null) {
      await tester.tap(skillFinder);
      await tester.pumpAndSettle();
      return;
    }
  }

  final activeCard = tester.widget<Text>(
    find.textContaining('ACTIVE CARD #'),
  );
  final activeCardLabel = activeCard.data!;
  final activeCardNumber = int.parse(
    activeCardLabel.split('#').last.split(':').first,
  );
  final activeIndex = activeCardNumber - 1;
  await tester.tap(find.byKey(const Key('battle_change_card_button')));
  await tester.pumpAndSettle();

  for (var index = 0; index < 4; index++) {
    if (index == activeIndex) continue;
    final card = find.byKey(Key('battle_switch_card_$index'));
    final isDefeated = find
        .descendant(of: card, matching: find.text('DEFEATED'))
        .evaluate()
        .isNotEmpty;
    if (!isDefeated) {
      await tester.tap(card);
      await tester.pumpAndSettle();
      return;
    }
  }

  fail('No living battle card is available to take a turn.');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'P1 end-to-end journey: explore capture -> cards -> battle -> account & FCM',
    (tester) async {
      await tester.pumpWidget(const PhotalchemyApp(showOpeningSequence: false));
      await tester.pumpAndSettle();

      // 1. Explore tab: capture and transmute a card (starts in KVKK Opt-In Off mode)
      expect(find.text('Capture & Transmute'), findsOneWidget);
      await tester.tap(find.text('Capture & Transmute'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // 2. Cards tab: verify starter card and synthesized card are listed
      await tester.tap(find.byIcon(Icons.style_outlined));
      await tester.pumpAndSettle();
      expect(find.text('starter-ember'), findsOneWidget);
      expect(find.text('card-2'), findsOneWidget);

      // 3. Battle tab: select enemy -> select team -> resolve simultaneous turn
      await tester.tap(find.byIcon(Icons.shield_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mission_start_mission-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('team_start_battle_button')));
      await tester.pumpAndSettle();
      await _chooseFirstStartingCharacter(tester);
      expect(find.text('Turn 1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('battle_skill_attack')));
      await tester.pumpAndSettle();
      expect(find.text('Turn 2'), findsOneWidget);

      // 4. Account tab: sign in, opt into FCM alerts, send demo alert, sign out
      await tester.tap(find.byIcon(Icons.person_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in with Google'));
      await tester.pumpAndSettle();
      expect(find.text('Alchemist Account'), findsOneWidget);

      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      final demoAlertButton = find.text('Send Demo FCM Alert');
      await tester.ensureVisible(demoAlertButton);
      await tester.tap(demoAlertButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('FCM [dungeon_alerts]:'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Sign Out'));
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('Guest Alchemist'), findsOneWidget);
    },
  );

  testWidgets(
    'P2 end-to-end journey: KVKK opt-in local location, gallery pick, battle persistence, and FCM events',
    (tester) async {
      await tester.pumpWidget(const PhotalchemyApp(showOpeningSequence: false));
      await tester.pumpAndSettle();

      // 1. Sign in and opt in to event-driven FCM notifications
      await tester.tap(find.byIcon(Icons.person_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in with Google'));
      await tester.pumpAndSettle();
      expect(
        find.text('Dungeon Record: 0W – 0L (0 matches)'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      // 2. Explore tab: verify KVKK Opt-In starts OFF by default
      await tester.tap(find.byIcon(Icons.explore_outlined));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('explore_cell_label'))).data,
        'Privacy Fallback Mode (No GPS)',
      );

      // 3. Pick from Gallery -> bypasses location completely
      await tester.tap(find.byKey(const Key('pick_gallery_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // 4. Explicitly Opt In to local location, travel to Citadel Ruins, and reach 4/4 decay
      await tester.tap(find.byKey(const Key('location_opt_out_chip')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Campus Plaza'), findsWidgets);

      await tester.tap(find.text('Citadel Ruins'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('explore_cell_label'))).data,
        contains('Citadel Ruins'),
      );

      for (var i = 0; i < 4; i++) {
        final captureButton = find.byKey(const Key('capture_camera_button'));
        await tester.ensureVisible(captureButton);
        await tester.pumpAndSettle();
        await tester.tap(captureButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pumpAndSettle();
        if (i == 3) {
          ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
              .removeCurrentSnackBar();
          await tester.pumpAndSettle();
          expect(find.textContaining('FCM [dungeon_alerts]:'), findsOneWidget);
        }
        ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
            .clearSnackBars();
        await tester.pumpAndSettle();
      }

      expect(
        tester
            .widget<Text>(find.byKey(const Key('explore_rarity_status')))
            .data,
        contains('Cell depleted (4/4)'),
      );

      // 5. Battle tab: select enemy -> team -> complete an encounter so BattleHistoryRecord persists
      await tester.tap(find.byIcon(Icons.shield_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mission_start_mission-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('team_start_battle_button')));
      await tester.pumpAndSettle();
      await _chooseFirstStartingCharacter(tester);

      var safetyCounter = 0;
      while (find.text('Play Again').evaluate().isEmpty && safetyCounter < 55) {
        await _playBattleTurn(tester);
        safetyCounter += 1;
      }
      expect(find.text('Play Again'), findsOneWidget);

      ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // 6. Account tab: verify battle history persists across sign-out/sign-in
      await tester.tap(find.byIcon(Icons.person_outline));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('account_battle_record')))
            .data,
        contains('(1 matches)'),
      );

      await tester.ensureVisible(find.text('Sign Out'));
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('Guest Alchemist'), findsOneWidget);

      await tester.tap(find.text('Sign in with Google'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('account_battle_record')))
            .data,
        contains('(1 matches)'),
      );
    },
  );
}
