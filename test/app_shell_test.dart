import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/app/app.dart';
import 'package:photalchemy/app/app_controller.dart';
import 'package:photalchemy/core/widgets/photalchemy_card_art.dart';
import 'package:photalchemy/features/auth/presentation/account_page.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/battle/domain/dungeon_mission.dart';
import 'package:photalchemy/features/battle/domain/card_skill.dart';
import 'package:photalchemy/features/battle/presentation/battle_page.dart';
import 'package:photalchemy/features/battle/presentation/team_select_page.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/collection/presentation/collection_page.dart';
import 'package:photalchemy/features/exploration/presentation/explore_page.dart';

class _AttackingEnemyPolicy implements EnemyPolicy {
  @override
  Future<String> chooseAction(EnemyObservation observation) async =>
      observation.legalActions
          .firstWhere((action) => action.cardType == CardType.attack)
          .id;
}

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

void main() {
  testWidgets('AppShell navigates between core screens', (tester) async {
    await tester.pumpWidget(const PhotalchemyApp(showOpeningSequence: false));

    // Explore tab is initial
    expect(find.text('Capture & Transmute'), findsOneWidget);

    // Navigate to Collection
    await tester.tap(find.byIcon(Icons.style_outlined));
    await tester.pumpAndSettle();
    expect(find.text('starter-ember'), findsOneWidget);

    // Navigate to Battle -> opens Step 1 Enemy Select first
    await tester.tap(find.byIcon(Icons.shield_outlined));
    await tester.pumpAndSettle();
    expect(find.text('MISSIONS'), findsOneWidget);
    expect(find.text('Cavern Apprentice'), findsOneWidget);

    // Navigate to Account
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    expect(find.text('Guest Alchemist'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
  });

  testWidgets(
    'AppShell connects Explore capture to Collection, Battle turns, and Account state',
    (tester) async {
      await tester.pumpWidget(const PhotalchemyApp(showOpeningSequence: false));

      // 1. Capture in Explore tab
      await tester.tap(find.text('Capture & Transmute'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);

      // Dismiss SnackBar so it doesn't obscure bottom action controls in subsequent tabs
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // 2. Collection has newly generated card
      await tester.tap(find.byIcon(Icons.style_outlined));
      await tester.pumpAndSettle();
      expect(find.text('card-2'), findsOneWidget);

      // 3. Battle 3-stage flow: Enemy Select -> Team Select -> Battle Arena
      await tester.tap(find.byIcon(Icons.shield_outlined));
      await tester.pumpAndSettle();
      expect(find.text('MISSIONS'), findsOneWidget);
      await tester.tap(find.byKey(const Key('mission_start_mission-1')));
      await tester.pumpAndSettle();
      expect(find.text('SELECT TEAM'), findsOneWidget);
      await tester.tap(find.byKey(const Key('team_start_battle_button')));
      await tester.pumpAndSettle();
      await _chooseFirstStartingCharacter(tester);
      expect(find.text('Turn 1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('battle_skill_attack')));
      await tester.pumpAndSettle();
      expect(find.text('Turn 2'), findsOneWidget);

      // 4. Sign in in Account tab and test FCM opt-in alert
      await tester.tap(find.byIcon(Icons.person_outline));
      await tester.pumpAndSettle();
      expect(find.text('Guest Alchemist'), findsOneWidget);
      await tester.tap(find.text('Sign in with Google'));
      await tester.pumpAndSettle();
      expect(find.text('Alchemist Account'), findsOneWidget);
      expect(find.text('alchemist@photalchemy.io'), findsOneWidget);

      // 5. Enable FCM Dungeon Alerts and trigger demo notification
      expect(find.text('Dungeon Alerts (FCM)'), findsOneWidget);
      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      final demoAlertButton = find.text('Send Demo FCM Alert');
      expect(demoAlertButton, findsOneWidget);
      await tester.ensureVisible(demoAlertButton);
      await tester.pumpAndSettle();
      await tester.tap(demoAlertButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('FCM [dungeon_alerts]:'), findsOneWidget);
    },
  );

  group('CollectionPage widget states', () {
    testWidgets('renders loading indicator when isLoading is true', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
            home: Scaffold(body: CollectionPage(isLoading: true))),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Loading your cards...'), findsOneWidget);
    });

    testWidgets('renders error banner and calls retry', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CollectionPage(
              errorMessage: 'Network timeout loading cards',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );
      expect(find.text('Network timeout loading cards'), findsOneWidget);
      await tester.tap(find.text('Try Again'));
      expect(retried, isTrue);
    });

    testWidgets('renders empty state when card list is empty', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: CollectionPage(cards: []))),
      );
      expect(find.text('No cards in collection yet'), findsOneWidget);
    });

    testWidgets('renders card grid when cards are provided', (tester) async {
      final sampleCards = [
        GameCard(
          id: 'card-1',
          ownerId: 'player',
          type: CardType.attack,
          rarity: CardRarity.epic,
          stats: const CardStats(strength: 8),
          generationVersion: 'color-v0',
        ),
        GameCard(
          id: 'card-2',
          ownerId: 'player',
          type: CardType.defense,
          rarity: CardRarity.common,
          stats: const CardStats(strength: 3),
          generationVersion: 'color-v0',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CollectionPage(cards: sampleCards)),
        ),
      );

      expect(find.text('ATTACK'), findsOneWidget);
      expect(find.text('DEFENSE'), findsOneWidget);
      expect(find.text('STR 8'), findsOneWidget);
      expect(find.text('STR 3'), findsOneWidget);
    });
  });

  group('BattlePage widget states', () {
    testWidgets('highlighted cards keep the outline without a glow',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PhotalchemyCardFrame(
              type: CardType.attack,
              isHighlighted: true,
            ),
          ),
        ),
      );

      final cardDecoration = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .single
          .decoration as BoxDecoration;
      expect(cardDecoration.border, isNotNull);
      expect(cardDecoration.boxShadow, isNull);
    });

    testWidgets('opens a starting-character submenu before the battle',
        (tester) async {
      final striker = GameCard(
        id: 'starter-striker',
        ownerId: 'player',
        type: CardType.attack,
        rarity: CardRarity.common,
        stats: const CardStats(strength: 4),
        generationVersion: 'color-v0',
      );
      final warden = GameCard(
        id: 'starter-warden',
        ownerId: 'player',
        type: CardType.defense,
        rarity: CardRarity.common,
        stats: const CardStats(strength: 3),
        generationVersion: 'color-v0',
      );
      List<GameCard>? startedTeam;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TeamSelectPage(
              mission: DungeonMission.all.first,
              availableCards: [striker, warden],
              initialTeam: [striker, warden],
              onBack: () {},
              onStartBattle: (team) => startedTeam = team,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('team_start_battle_button')));
      await tester.pumpAndSettle();

      expect(find.text('CHOOSE STARTING CHARACTER'), findsOneWidget);
      expect(find.byKey(const Key('team_start_with_starter-striker')),
          findsOneWidget);
      expect(find.byKey(const Key('team_start_with_starter-warden')),
          findsOneWidget);

      await tester.tap(
        find.byKey(const Key('team_start_with_starter-warden')),
      );
      await tester.pumpAndSettle();
      expect(startedTeam?.map((card) => card.id).toList(), [
        'starter-warden',
        'starter-striker',
      ]);
    });

    testWidgets('renders HP, shields, turn number and action chips', (
      tester,
    ) async {
      LegalEnemyAction? selected;
      final action = LegalEnemyAction(
        id: 'fire-strike',
        cardType: CardType.attack,
        strength: 5,
        effectDescription: 'Deal 5 damage',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BattlePage(
              enemyHp: 8,
              maxEnemyHp: 10,
              playerHp: 4,
              maxPlayerHp: 10,
              turnNumber: 3,
              legalActions: [action],
              onActionSelected: (a) => selected = a,
            ),
          ),
        ),
      );

      expect(find.text('Turn 3'), findsOneWidget);
      expect(find.text('HP: 8 / 10  (Shield: 0)'), findsOneWidget);
      expect(find.text('HP: 4 / 10  (Shield: 0)'), findsOneWidget);

      await tester.tap(find.text('fire-strike (5)'));
      expect(selected?.id, 'fire-strike');
    });

    testWidgets('shows resolving turn spinner', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BattlePage(isResolvingTurn: true)),
        ),
      );
      expect(find.text('Resolving combat turn...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('disables attack and defend skills while recharging',
        (tester) async {
      var selectedSkill = false;
      final card = GameCard(
        id: 'cooldown-card',
        ownerId: 'player',
        type: CardType.attack,
        rarity: CardRarity.common,
        stats: const CardStats(strength: 4),
        generationVersion: 'color-v0',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BattlePage(
              teamCards: [card],
              activeCardSkills: BattleCardSkillSet.forCard(card),
              attackCooldown: 1,
              defendCooldown: 1,
              specialCooldown: 2,
              onSkillSelected: (_) => selectedSkill = true,
            ),
          ),
        ),
      );

      expect(find.text('RECHARGE (1T)'), findsNWidgets(2));
      expect(find.text('RECHARGE (2T)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('battle_skill_attack')));
      await tester.tap(find.byKey(const Key('battle_skill_defend')));
      await tester.tap(find.byKey(const Key('battle_skill_special')));
      expect(selectedSkill, isFalse);
    });

    testWidgets('shows stun badges, turn summary and Play Again on game over',
        (tester) async {
      var resetCalled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BattlePage(
              enemyHp: 0,
              isEnemyStunned: true,
              isGameOver: true,
              lastTurnSummary: 'Player dealt 4 damage.',
              onResetBattle: () => resetCalled = true,
            ),
          ),
        ),
      );

      expect(find.text('STUNNED'), findsOneWidget);
      expect(find.text('Player dealt 4 damage.'), findsOneWidget);
      expect(find.text('DRAW'), findsOneWidget);
      await tester.tap(find.text('Play Again'));
      expect(resetCalled, isTrue);
    });
  });

  group('ExplorePage widget states', () {
    testWidgets('shows permission prompt when permission is denied', (
      tester,
    ) async {
      var permissionRequested = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExplorePage(
              hasPermission: false,
              onRequestPermission: () => permissionRequested = true,
            ),
          ),
        ),
      );

      expect(find.text('Camera Access Required'), findsOneWidget);
      await tester.tap(find.text('Grant Camera Permission'));
      expect(permissionRequested, isTrue);
    });

    testWidgets('triggers capture callback', (tester) async {
      var captured = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExplorePage(onCapture: () => captured = true),
          ),
        ),
      );

      await tester.tap(find.text('Capture & Transmute'));
      expect(captured, isTrue);
      await tester.pump();
      expect(
        find.text('Running on-device YOLO rarity & color transmutation...'),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 700));
    });
  });

  group('AccountPage widget states', () {
    testWidgets('shows guest mode and sign in button', (tester) async {
      var signedIn = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccountPage(
              isAuthenticated: false,
              onSignIn: () => signedIn = true,
            ),
          ),
        ),
      );

      expect(find.text('Guest Alchemist'), findsOneWidget);
      await tester.tap(find.text('Sign in with Google'));
      expect(signedIn, isTrue);
    });

    testWidgets('shows authenticated profile and sign out button', (
      tester,
    ) async {
      var signedOut = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccountPage(
              isAuthenticated: true,
              email: 'alchemist@photalchemy.io',
              onSignOut: () => signedOut = true,
            ),
          ),
        ),
      );

      expect(find.text('Alchemist Account'), findsOneWidget);
      expect(find.text('alchemist@photalchemy.io'), findsOneWidget);
      await tester.tap(find.text('Sign Out'));
      expect(signedOut, isTrue);
    });
  });

  group('OpeningSequencePage and MainMenuView', () {
    testWidgets(
      'opening animation completes into Main Menu with all actions',
      (tester) async {
        await tester.pumpWidget(const PhotalchemyApp());

        // Initially plays the opening flask canvas before transitioning.
        expect(
            find.byKey(const Key('opening_sequence_canvas')), findsOneWidget);
        expect(find.text('PHOTALCHEMY'), findsNothing);

        // Advance past the 4200ms intro + 450ms AnimatedSwitcher transition.
        await tester.pump(const Duration(milliseconds: 4300));
        await tester.pumpAndSettle();

        expect(find.text('PHOTALCHEMY'), findsOneWidget);
        expect(find.text('PLAY BATTLE'), findsOneWidget);
        expect(find.text('BREW CARD'), findsOneWidget);
        expect(find.text('MY DECK'), findsOneWidget);
        expect(find.text('QUIT'), findsOneWidget);
        expect(find.byKey(const Key('menu_settings_button')), findsOneWidget);
      },
    );

    testWidgets('tap-to-skip during intro jumps straight to Main Menu', (
      tester,
    ) async {
      await tester.pumpWidget(const PhotalchemyApp());

      expect(find.byKey(const Key('opening_sequence_canvas')), findsOneWidget);
      await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
      await tester.pumpAndSettle();

      expect(find.text('PHOTALCHEMY'), findsOneWidget);
      expect(find.text('PLAY BATTLE'), findsOneWidget);
    });

    testWidgets('main menu uses the available vertical space', (tester) async {
      tester.view.physicalSize = const Size(432, 984);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const PhotalchemyApp());
      await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
      await tester.pumpAndSettle();

      final quitButton =
          tester.getRect(find.byKey(const Key('menu_quit_button')));
      expect(quitButton.center.dy, greaterThan(700));
    });

    testWidgets(
      'PLAY BATTLE opens Enemy Select -> Team Select -> Battle Arena, and home returns to Main Menu',
      (tester) async {
        await tester.pumpWidget(const PhotalchemyApp());
        await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('menu_play_battle_button')));
        await tester.pumpAndSettle();
        expect(find.text('MISSIONS'), findsOneWidget);
        expect(find.text('Cavern Apprentice'), findsOneWidget);

        await tester.tap(find.byKey(const Key('mission_start_mission-1')));
        await tester.pumpAndSettle();
        expect(find.text('SELECT TEAM'), findsOneWidget);

        // Team Select BACK returns to Enemy Select
        await tester.tap(find.byKey(const Key('team_select_back_button')));
        await tester.pumpAndSettle();
        expect(find.text('MISSIONS'), findsOneWidget);

        // Select enemy then confirm team -> enters Battle Arena
        await tester.tap(find.byKey(const Key('mission_start_mission-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('team_start_battle_button')));
        await tester.pumpAndSettle();
        await _chooseFirstStartingCharacter(tester);
        expect(find.text('Cavern Apprentice'), findsOneWidget);
        expect(find.text('Turn 1'), findsOneWidget);

        await tester.tap(find.byKey(const Key('return_to_menu_button')));
        await tester.pumpAndSettle();
        expect(find.text('PHOTALCHEMY'), findsOneWidget);
      },
    );

    testWidgets('Mission Select BACK button returns to Main Menu', (
      tester,
    ) async {
      await tester.pumpWidget(const PhotalchemyApp());
      await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('menu_play_battle_button')));
      await tester.pumpAndSettle();
      expect(find.text('MISSIONS'), findsOneWidget);

      await tester.tap(find.byKey(const Key('mission_select_back_button')));
      await tester.pumpAndSettle();
      expect(find.text('PHOTALCHEMY'), findsOneWidget);
    });

    testWidgets('BREW CARD enters Explore tab with Photo Brewing UI', (
      tester,
    ) async {
      await tester.pumpWidget(const PhotalchemyApp());
      await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('menu_brew_card_button')));
      await tester.pumpAndSettle();
      expect(find.text('PHOTO BREWING'), findsOneWidget);
      expect(find.text('SCAN OBJECT'), findsOneWidget);
      expect(find.text('Capture & Transmute'), findsOneWidget);
    });

    testWidgets('MY DECK enters Cards tab', (tester) async {
      await tester.pumpWidget(const PhotalchemyApp());
      await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('menu_my_deck_button')));
      await tester.pumpAndSettle();
      expect(find.text('starter-ember'), findsOneWidget);
    });

    testWidgets('Settings gear enters Account tab', (tester) async {
      await tester.pumpWidget(const PhotalchemyApp());
      await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('menu_settings_button')));
      await tester.pumpAndSettle();
      expect(find.text('Guest Alchemist'), findsOneWidget);
    });

    testWidgets('QUIT button invokes onQuit', (tester) async {
      var quitCalled = false;
      await tester.pumpWidget(
        PhotalchemyApp(onQuit: () => quitCalled = true),
      );
      await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('menu_quit_button')));
      await tester.tap(find.byKey(const Key('menu_quit_button')));
      await tester.pumpAndSettle();
      expect(quitCalled, isTrue);
    });
  });

  group('4 Controlled Main Character Cards', () {
    testWidgets(
      'BattlePage renders all 4 character cards and updates selection on tap',
      (tester) async {
        final controller = AppController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListenableBuilder(
                listenable: controller,
                builder: (context, _) {
                  return BattlePage(
                    turnNumber: controller.battleState.turnNumber,
                    legalActions: controller.playerActions,
                    onActionSelected: controller.playBattleTurn,
                  );
                },
              ),
            ),
          ),
        );

        expect(find.text('STRIKER'), findsWidgets);
        expect(find.text('WARDEN'), findsWidgets);
        expect(find.text('FLARE'), findsWidgets);
        expect(find.text('MIRAGE'), findsWidgets);
        expect(find.byType(PhotalchemyCardFrame), findsNWidgets(6));

        await tester.tap(find.text('stun-blast (2)'));
        await tester.pumpAndSettle();
        expect(find.text('Turn 2'), findsOneWidget);
      },
    );
  });

  group('AccountPage Settings, Remember Me, and Delete Account', () {
    testWidgets(
      'supports Remember Me, Forgot Password, and password visibility toggle',
      (tester) async {
        bool? remembered;
        String? resetEmail;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AccountPage(
                isAuthenticated: false,
                rememberMe: true,
                onSignInWithEmail: (_, __) {},
                onToggleRememberMe: (val) => remembered = val,
                onResetPassword: (email) => resetEmail = email,
              ),
            ),
          ),
        );

        await tester
            .tap(find.byKey(const Key('auth_toggle_password_visibility')));
        await tester.pumpAndSettle();
        final passwordField = tester.widget<TextField>(
          find.byKey(const Key('auth_password_field')),
        );
        expect(passwordField.obscureText, isFalse);

        await tester.tap(find.byKey(const Key('account_remember_me_checkbox')));
        await tester.pumpAndSettle();
        expect(remembered, isFalse);

        await tester.tap(find.byKey(const Key('auth_reset_password_button')));
        await tester.pumpAndSettle();
        expect(resetEmail, 'alchemist@photalchemy.io');
      },
    );

    testWidgets(
      'opens Delete Account confirmation dialog and invokes onDeleteAccount',
      (tester) async {
        var deleted = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AccountPage(
                isAuthenticated: true,
                email: 'alchemist@photalchemy.io',
                onSignOut: () {},
                onDeleteAccount: () async => deleted = true,
              ),
            ),
          ),
        );

        await tester
            .ensureVisible(find.byKey(const Key('account_delete_button')));
        await tester.tap(find.byKey(const Key('account_delete_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('delete_account_dialog')), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('confirm_delete_account_button')),
        );
        await tester.pumpAndSettle();
        expect(deleted, isTrue);
      },
    );
  });

  group('ExplorePage post-pick smooth brew animation', () {
    testWidgets(
      'waits for photo selection before animating and reveals minted card smoothly',
      (tester) async {
        var brewSeq = 0;
        GameCard? minted;
        late StateSetter rebuild;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  rebuild = setState;
                  return ExplorePage(
                    brewSequenceId: brewSeq,
                    lastMintedCard: minted,
                    onCapture: () {},
                  );
                },
              ),
            ),
          ),
        );

        // Tapping capture before a photo is returned does NOT start animation
        // or show the standalone analyzing spinner.
        await tester.tap(find.text('Capture & Transmute'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('SCAN OBJECT'), findsOneWidget);
        expect(
          find.text('Running on-device YOLO rarity & color transmutation...'),
          findsNothing,
        );

        // Once photo is picked/taken and card is minted, brewSequenceId increments
        // and triggers the single 1800ms transmutation reveal onto the minted card.
        rebuild(() {
          brewSeq = 1;
          minted = GameCard(
            id: 'card-99',
            ownerId: 'player',
            type: CardType.stun,
            rarity: CardRarity.epic,
            stats: const CardStats(strength: 9),
            generationVersion: 'yolo-v1',
          );
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('SCAN OBJECT'), findsNothing);

        await tester.pumpAndSettle();
        expect(find.text('FLARE'), findsOneWidget);
      },
    );
  });

  group('CollectionPage deck filtering and Card Inspector', () {
    testWidgets(
      'filters by archetype and opens Card Inspector with dismantle action',
      (tester) async {
        String? dismantledId;
        final cards = [
          GameCard(
            id: 'starter-ember',
            ownerId: 'player',
            type: CardType.attack,
            rarity: CardRarity.common,
            stats: const CardStats(strength: 4),
            generationVersion: 'color-v0',
          ),
          GameCard(
            id: 'card-7',
            ownerId: 'player',
            type: CardType.defense,
            rarity: CardRarity.rare,
            stats: const CardStats(strength: 7),
            generationVersion: 'yolo-v1',
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CollectionPage(
                cards: cards,
                onDeleteCard: (id) async => dismantledId = id,
              ),
            ),
          ),
        );

        expect(find.text('starter-ember'), findsOneWidget);
        expect(find.text('card-7'), findsOneWidget);

        // Filter to DEFENSE only
        await tester.tap(find.byKey(const Key('deck_filter_defense')));
        await tester.pumpAndSettle();
        expect(find.text('starter-ember'), findsNothing);
        expect(find.text('card-7'), findsOneWidget);

        // Back to ALL
        await tester.tap(find.byKey(const Key('deck_filter_all')));
        await tester.pumpAndSettle();
        expect(find.text('starter-ember'), findsOneWidget);

        // Tap card-7 to open inspector and dismantle
        await tester.tap(find.text('card-7'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('card_detail_dialog')), findsOneWidget);
        expect(find.text('WARDEN'), findsOneWidget);

        await tester.tap(find.byKey(const Key('delete_card_button')));
        await tester.pumpAndSettle();
        expect(dismantledId, 'card-7');
      },
    );
  });

  group('First-Launch Account Gate & Main Menu Status Banner', () {
    testWidgets(
      'requireAccountOnLaunch gates to AccountWelcomePage after intro, supports Continue as Guest and Sign In',
      (tester) async {
        final controller = AppController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          PhotalchemyApp(
            controller: controller,
            requireAccountOnLaunch: true,
          ),
        );

        // Tap opening sequence -> enters AccountWelcomePage when unauthenticated.
        await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
        await tester.pumpAndSettle();
        expect(find.text('SAVE YOUR ALCHEMIST DECK'), findsOneWidget);
        expect(
          find.byKey(const Key('welcome_continue_guest_button')),
          findsOneWidget,
        );

        // Continuing as Guest unlocks Main Menu with GUEST banner.
        await tester.ensureVisible(
          find.byKey(const Key('welcome_continue_guest_button')),
        );
        await tester
            .tap(find.byKey(const Key('welcome_continue_guest_button')));
        await tester.pumpAndSettle();
        expect(find.text('PLAY BATTLE'), findsOneWidget);
        expect(find.text('GUEST · SIGN IN'), findsOneWidget);
      },
    );

    testWidgets(
      'requireAccountOnLaunch auto-advances into MainMenuView on sign in and skips gate when remembered',
      (tester) async {
        final controller = AppController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          PhotalchemyApp(
            controller: controller,
            requireAccountOnLaunch: true,
          ),
        );

        await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('welcome_email_field')),
          'master@photalchemy.io',
        );
        await tester.enterText(
          find.byKey(const Key('welcome_password_field')),
          'Photalchemy2026!',
        );
        await tester
            .ensureVisible(find.byKey(const Key('welcome_sign_in_button')));
        await tester.tap(find.byKey(const Key('welcome_sign_in_button')));
        await tester.pumpAndSettle();

        // Advances straight to Main Menu with authenticated badge.
        expect(find.text('PLAY BATTLE'), findsOneWidget);
        expect(find.text('MASTER ALCHEMIST'), findsOneWidget);

        // Already authenticated launch skips welcome gate cleanly.
        await tester.pumpWidget(
          PhotalchemyApp(
            key: const ValueKey('relaunch_authed'),
            controller: controller,
            requireAccountOnLaunch: true,
          ),
        );
        await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
        await tester.pumpAndSettle();
        expect(find.text('SAVE YOUR ALCHEMIST DECK'), findsNothing);
        expect(find.text('PLAY BATTLE'), findsOneWidget);
      },
    );
  });

  group('Active Card RPG Skill Menu & 4-Card Switcher', () {
    testWidgets(
      'displays 3 skills (Attack, Defend, Card Special) + Change Card and switches among 4 team cards',
      (tester) async {
        final controller = AppController(
          enemyPolicy: _AttackingEnemyPolicy(),
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(PhotalchemyApp(controller: controller));
        await tester.tap(find.byKey(const Key('opening_sequence_canvas')));
        await tester.pumpAndSettle();

        // Enter Battle -> Select Stage 1 -> Start Battle with 4-card squad
        await tester.tap(find.byKey(const Key('menu_play_battle_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('mission_start_mission-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('team_start_battle_button')));
        await tester.pumpAndSettle();
        await _chooseFirstStartingCharacter(tester);

        // Wait: team has starter-ember (Attack -> FLAME SLASH). Verify 2x2 command grid.
        expect(find.byKey(const Key('battle_skill_attack')), findsOneWidget);
        expect(find.byKey(const Key('battle_skill_defend')), findsOneWidget);
        expect(find.byKey(const Key('battle_skill_special')), findsOneWidget);
        expect(
          find.byKey(const Key('battle_change_card_button')),
          findsOneWidget,
        );
        for (var index = 0; index < 4; index++) {
          expect(find.byKey(Key('battle_enemy_card_$index')), findsOneWidget);
        }
        expect(find.text('COSTS 1 TURN'), findsOneWidget);
        expect(find.text('FLAME SLASH'), findsOneWidget);

        // Execute basic Attack skill
        await tester.tap(find.byKey(const Key('battle_skill_attack')));
        await tester.pumpAndSettle();
        expect(find.text('Turn 2'), findsOneWidget);

        // Switch controller team to 4 distinct archetypes and open Switcher UI
        controller.startBattleWithTeam(
          controller.activeMission!,
          [
            GameCard(
              id: 'card-atk',
              ownerId: 'player',
              type: CardType.attack,
              rarity: CardRarity.epic,
              stats: const CardStats(strength: 6),
              generationVersion: 'yolo-v1',
            ),
            GameCard(
              id: 'card-def',
              ownerId: 'player',
              type: CardType.defense,
              rarity: CardRarity.rare,
              stats: const CardStats(strength: 5),
              generationVersion: 'yolo-v1',
            ),
            GameCard(
              id: 'card-stun',
              ownerId: 'player',
              type: CardType.stun,
              rarity: CardRarity.uncommon,
              stats: const CardStats(strength: 4),
              generationVersion: 'yolo-v1',
            ),
            GameCard(
              id: 'card-refl',
              ownerId: 'player',
              type: CardType.reflect,
              rarity: CardRarity.common,
              stats: const CardStats(strength: 5),
              generationVersion: 'yolo-v1',
            ),
          ],
        );
        await tester.pumpAndSettle();

        expect(find.text('FLAME SLASH'), findsOneWidget);
        await tester.tap(find.byKey(const Key('battle_change_card_button')));
        await tester.pumpAndSettle();

        expect(find.text('SWITCH CARD (4/4)'), findsOneWidget);
        await tester.tap(find.byKey(const Key('battle_switch_card_2')));
        await tester.pumpAndSettle();

        // Card #3 (Stun / Flare) is now active with its unique SOLAR STUN skill.
        expect(find.text('SOLAR STUN'), findsOneWidget);
        expect(find.text('Turn 2'), findsOneWidget);
        await tester.tap(find.byKey(const Key('battle_change_card_button')));
        await tester.pumpAndSettle();
        expect(find.textContaining('HP '), findsWidgets);

        final team = controller.activeBattleTeam;
        controller.startBattleWithTeam(controller.activeMission!, team);
        for (var turn = 0; turn < 7; turn++) {
          await controller.switchActiveBattleCard(turn.isEven ? 1 : 0);
        }
        expect(controller.activeBattleCombatant.isDefeated, isTrue);
        expect(controller.battleState.isGameOver, isFalse);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('battle_change_card_button')));
        await tester.pumpAndSettle();
        expect(find.text('SWITCH CARD (4/4)'), findsOneWidget);
        await tester.tap(find.byKey(const Key('battle_switch_card_2')));
        await tester.pumpAndSettle();
        expect(find.text('SOLAR STUN'), findsOneWidget);
      },
    );
  });
}
