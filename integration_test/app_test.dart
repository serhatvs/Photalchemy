import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:photalchemy/app/app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'P1 end-to-end journey: explore capture -> cards -> battle -> account & FCM',
    (tester) async {
      await tester.pumpWidget(const PhotalchemyApp());
      await tester.pumpAndSettle();

      // 1. Explore tab: capture and transmute a card
      expect(find.text('Capture & Transmute'), findsOneWidget);
      await tester.tap(find.text('Capture & Transmute'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);

      // Allow SnackBar to dismiss before switching tabs
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // 2. Cards tab: verify starter card and synthesized card are listed
      await tester.tap(find.byIcon(Icons.style_outlined));
      await tester.pumpAndSettle();
      expect(find.text('starter-ember'), findsOneWidget);
      expect(find.text('card-2'), findsOneWidget);

      // 3. Battle tab: resolve a simultaneous turn
      await tester.tap(find.byIcon(Icons.shield_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Turn 1'), findsOneWidget);
      await tester.tap(find.text('slash (4)'));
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
    'P2 end-to-end journey: multi-cell exploration, privacy opt-out, battle persistence, and FCM events',
    (tester) async {
      await tester.pumpWidget(const PhotalchemyApp());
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

      // 2. Explore tab: travel to Citadel Ruins and reach 4/4 cell decay
      await tester.tap(find.byIcon(Icons.explore_outlined));
      await tester.pumpAndSettle();
      expect(find.textContaining('Campus Plaza'), findsWidgets);

      await tester.tap(find.text('Citadel Ruins'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('explore_cell_label'))).data,
        contains('Citadel Ruins'),
      );

      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('Capture & Transmute'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pumpAndSettle();
        if (i == 3) {
          // Dismiss the synthesis SnackBar to surface the queued FCM event alert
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

      // 3. Toggle privacy opt-out, capture in fallback mode, and re-enable
      await tester.tap(find.byKey(const Key('location_opt_out_chip')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('explore_cell_label'))).data,
        'Privacy Fallback Mode (No GPS)',
      );

      await tester.tap(find.text('Capture & Transmute'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
          .clearSnackBars();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('location_opt_out_chip')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('explore_cell_label'))).data,
        contains('Citadel Ruins'),
      );

      // 4. Battle tab: complete an encounter so BattleHistoryRecord persists
      await tester.tap(find.byIcon(Icons.shield_outlined));
      await tester.pumpAndSettle();

      var safetyCounter = 0;
      while (find.text('Play Again').evaluate().isEmpty && safetyCounter < 55) {
        await tester.tap(find.text('slash (4)'));
        await tester.pumpAndSettle();
        safetyCounter += 1;
      }
      expect(find.text('Play Again'), findsOneWidget);

      ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // 5. Account tab: verify battle history persists across sign-out/sign-in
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
