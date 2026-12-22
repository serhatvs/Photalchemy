import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/app/app_controller.dart';
import 'package:photalchemy/core/notifications/notification_service.dart';
import 'package:photalchemy/core/permissions/runtime_permission_service.dart';
import 'package:photalchemy/core/storage/firestore_gateway.dart';
import 'package:photalchemy/features/auth/domain/account_preferences_store.dart';
import 'package:photalchemy/features/auth/domain/auth_repository.dart';
import 'package:photalchemy/features/auth/domain/battle_history_repository.dart';
import 'package:photalchemy/features/auth/domain/profile_repository.dart';
import 'package:photalchemy/features/battle/domain/dungeon_mission.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/camera/photo_capture_service.dart';
import 'package:photalchemy/features/cards/data/firestore_card_repository.dart';
import 'package:photalchemy/features/cards/domain/card_repository.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/cards/domain/local_card_store.dart';
import 'package:photalchemy/features/exploration/domain/rarity_policy.dart';

class _HangingEnemyPolicy implements EnemyPolicy {
  @override
  Future<String> chooseAction(EnemyObservation observation) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return observation.legalActions.first.id;
  }
}

class _AttackingEnemyPolicy implements EnemyPolicy {
  @override
  Future<String> chooseAction(EnemyObservation observation) async =>
      observation.legalActions
          .firstWhere((action) => action.cardType == CardType.attack)
          .id;
}

class _StunningEnemyPolicy implements EnemyPolicy {
  @override
  Future<String> chooseAction(EnemyObservation observation) async {
    for (final action in observation.legalActions) {
      if (action.cardType == CardType.stun) return action.id;
    }
    return observation.legalActions
        .firstWhere((action) => action.cardType == CardType.attack)
        .id;
  }
}

class _ControllablePermissionService implements RuntimePermissionService {
  bool cameraGranted = true;
  bool locationGranted = true;
  bool notificationsGranted = true;
  int openedSettingsCount = 0;

  @override
  Future<bool> requestCameraPermission() async => cameraGranted;

  @override
  Future<bool> requestCoarseLocationPermission() async => locationGranted;

  @override
  Future<bool> requestNotificationPermission() async => notificationsGranted;

  @override
  Future<void> openAppSettings() async {
    openedSettingsCount += 1;
  }
}

class _FailingOnceCardRepository implements CardRepository {
  _FailingOnceCardRepository(this._inner);

  final CardRepository _inner;
  bool _failedOnce = false;

  @override
  Future<List<GameCard>> getCards({required String userId}) =>
      _inner.getCards(userId: userId);

  @override
  Future<void> saveCard(
      {required String userId, required GameCard card}) async {
    if (!_failedOnce) {
      _failedOnce = true;
      throw const CardRepositoryException('Transient network error');
    }
    await _inner.saveCard(userId: userId, card: card);
  }

  @override
  Future<void> deleteCard({required String userId, required String cardId}) =>
      _inner.deleteCard(userId: userId, cardId: cardId);
}

void main() {
  group('AppController', () {
    test('captures through ColorFeatureExtractor across all 4 card archetypes',
        () async {
      final controller = AppController();
      addTearDown(controller.dispose);

      expect(controller.collection, hasLength(1));

      await controller.captureAndTransmute();
      await controller.captureAndTransmute();
      await controller.captureAndTransmute();
      await controller.captureAndTransmute();

      expect(controller.collection, hasLength(5));
      final generatedTypes =
          controller.collection.take(4).map((card) => card.type).toSet();
      expect(
        generatedTypes,
        containsAll([
          CardType.attack,
          CardType.defense,
          CardType.stun,
          CardType.reflect,
        ]),
      );
    });

    test(
        'persists cards on sign-in with zero location data in Firestore and clears on sign-out',
        () async {
      final auth = MockAuthRepository();
      final gateway = RuleEnforcingInMemoryFirestoreGateway();
      final cardsRepo = FirestoreCardRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final profileRepo = FirestoreProfileRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );

      final controller = AppController(
        authRepository: auth,
        cardRepository: cardsRepo,
        profileRepository: profileRepo,
      );
      addTearDown(controller.dispose);

      await controller.signInWithGoogle();
      expect(controller.isAuthenticated, isTrue);

      await controller.toggleLocationOptOut(false);
      await controller.captureAndTransmute();
      expect(controller.currentCellCaptures, 1);

      final saved = await cardsRepo.getCards(userId: controller.userId!);
      expect(saved, hasLength(1));
      expect(saved.first.id, 'card-2');

      // Verify raw Firestore profile document contains ZERO location/cell fields
      final rawProfileDoc = await gateway.getDocument(
        path: 'users/${controller.userId}',
        authenticatedUid: controller.userId,
      );
      expect(rawProfileDoc, isNotNull);
      expect(rawProfileDoc!.containsKey('cellCaptureCounts'), isFalse);
      expect(rawProfileDoc.containsKey('location'), isFalse);

      await controller.signOut();
      expect(controller.isAuthenticated, isFalse);
      expect(controller.currentCellCaptures, 0);
      expect(controller.collection, hasLength(1));
      expect(controller.collection.first.id, 'starter-ember');

      await controller.signInWithGoogle();
      expect(controller.collection.any((c) => c.id == 'card-2'), isTrue);
    });

    test('surfaces offline Firestore error cleanly without crashing', () async {
      final auth = MockAuthRepository();
      final gateway = RuleEnforcingInMemoryFirestoreGateway();
      final cardsRepo = FirestoreCardRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final profileRepo = FirestoreProfileRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );

      final controller = AppController(
        authRepository: auth,
        cardRepository: cardsRepo,
        profileRepository: profileRepo,
      );
      addTearDown(controller.dispose);

      await controller.signInWithGoogle();
      gateway.simulateOffline = true;
      await controller.reloadCollection();

      expect(controller.collectionErrorMessage, isNotNull);
      expect(controller.isCollectionLoading, isFalse);
    });

    test('persists final HP above 10 from a later mission without clamping',
        () async {
      final auth = MockAuthRepository();
      final gateway = RuleEnforcingInMemoryFirestoreGateway();
      final battleRepo = FirestoreBattleHistoryRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final controller = AppController(
        authRepository: auth,
        battleHistoryRepository: battleRepo,
        enemyPolicy: _AttackingEnemyPolicy(),
      );
      addTearDown(controller.dispose);

      await controller.signInWithGoogle();
      controller.startBattleWithTeam(
        DungeonMission.all.last,
        [controller.collection.first],
      );

      final defensiveAction = LegalEnemyAction(
        id: 'defend',
        cardType: CardType.defense,
        strength: 1,
        effectDescription: 'Reduce incoming damage',
      );
      for (var turn = 0;
          turn < 12 && !controller.battleState.isGameOver;
          turn++) {
        await controller.playBattleTurn(defensiveAction);
      }

      expect(controller.battleState.isGameOver, isTrue);
      final battles = await battleRepo.getBattles(userId: controller.userId!);
      expect(battles, hasLength(1));
      expect(battles.single.playerFinalHp, 0);
      expect(battles.single.enemyFinalHp, 18);
    });

    test('falls back safely when enemy policy times out during battle turn',
        () async {
      final safePolicy = SafeFallbackEnemyPolicy(
        primaryPolicy: _HangingEnemyPolicy(),
        timeout: const Duration(milliseconds: 20),
      );
      final controller = AppController(enemyPolicy: safePolicy);
      addTearDown(controller.dispose);

      await controller.playBattleTurn(controller.playerActions.first);

      expect(safePolicy.fallbackActivations, 1);
      expect(controller.battleState.turnNumber, 2);
      expect(controller.lastTurnSummary, isNotNull);

      controller.resetBattle();
      expect(controller.battleState.turnNumber, 1);
      expect(controller.lastTurnSummary, isNull);
    });

    test(
        'blocks camera capture when camera permission denied, allows gallery pick without camera/location, and handles FCM denial',
        () async {
      final notifications = MockFcmNotificationService(simulateDenial: true);
      final controller = AppController(notificationService: notifications);
      addTearDown(controller.dispose);

      controller.setCameraPermission(false);
      await controller.captureAndTransmute();
      expect(controller.collection, hasLength(1));

      // Gallery pick still works when camera is denied and skips location
      await controller.pickFromGalleryAndTransmute();
      expect(controller.collection, hasLength(2));
      expect(controller.lastPhotoSource, PhotoSourceType.gallery);
      expect(controller.lastRarityEvaluation?.locationModifier, 0.0);

      controller.grantCameraPermission();
      controller.setLocationPermission(LocationPermission.optedOut);
      await controller.captureAndTransmute();
      expect(controller.collection, hasLength(3));

      await controller.signInWithGoogle();
      await controller.toggleNotifications(true);
      expect(controller.notificationsEnabled, isFalse);
    });

    test('signs in with Firebase email and password and creates profile',
        () async {
      final auth = MockAuthRepository();
      final gateway = RuleEnforcingInMemoryFirestoreGateway();
      final profileRepo = FirestoreProfileRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final controller = AppController(
        authRepository: auth,
        profileRepository: profileRepo,
      );
      addTearDown(controller.dispose);

      await controller.signInWithEmailAndPassword(
        email: 'alchemist@photalchemy.io',
        password: 'Photalchemy2026!',
      );
      expect(controller.isAuthenticated, isTrue);
      expect(controller.userEmail, 'alchemist@photalchemy.io');

      final profile = await profileRepo.getProfile(userId: controller.userId!);
      expect(profile?.email, 'alchemist@photalchemy.io');

      await controller.signOut();
      await controller.registerWithEmailAndPassword(
        email: 'invalid-email',
        password: '123',
      );
      expect(controller.isAuthenticated, isFalse);
      expect(controller.authErrorMessage, isNotNull);
    });

    test(
        'avoids card ID collisions when guest captures before sign-in and replaces guest cards on sign-in',
        () async {
      final auth = MockAuthRepository();
      final gateway = RuleEnforcingInMemoryFirestoreGateway();
      final cardsRepo = FirestoreCardRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final profileRepo = FirestoreProfileRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );

      final controller1 = AppController(
        authRepository: auth,
        cardRepository: cardsRepo,
        profileRepository: profileRepo,
      );
      addTearDown(controller1.dispose);

      await controller1.signInWithGoogle();
      await controller1.captureAndTransmute();
      expect(controller1.collection.map((c) => c.id), contains('card-2'));
      await controller1.signOut();

      await controller1.captureAndTransmute();
      await controller1.signInWithGoogle();

      expect(controller1.collection.every((c) => c.ownerId != 'guest'), isTrue);

      await controller1.captureAndTransmute();
      final persisted = await cardsRepo.getCards(userId: controller1.userId!);
      expect(persisted, hasLength(2));
    });

    test(
        'deleteAccountAndData removes persisted cards, battle history, profile, and signs out',
        () async {
      final auth = MockAuthRepository();
      final gateway = RuleEnforcingInMemoryFirestoreGateway();
      final cardsRepo = FirestoreCardRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final profileRepo = FirestoreProfileRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final battleRepo = FirestoreBattleHistoryRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );

      final controller = AppController(
        authRepository: auth,
        cardRepository: cardsRepo,
        profileRepository: profileRepo,
        battleHistoryRepository: battleRepo,
      );
      addTearDown(controller.dispose);

      await controller.signInWithGoogle();
      final uid = controller.userId!;
      await controller.captureAndTransmute();
      await battleRepo.recordBattle(
        userId: uid,
        record: BattleHistoryRecord(
          id: 'battle-1',
          userId: uid,
          outcome: BattleOutcome.victory,
          turnsPlayed: 4,
          playerFinalHp: 7,
          enemyFinalHp: 0,
        ),
      );
      await controller.reloadBattleHistory();
      expect(await cardsRepo.getCards(userId: uid), hasLength(1));
      expect(await battleRepo.getBattles(userId: uid), hasLength(1));
      expect(await profileRepo.getProfile(userId: uid), isNotNull);

      await controller.deleteAccountAndData();

      expect(controller.isAuthenticated, isFalse);
      expect(controller.userId, isNull);
      expect(controller.collection, hasLength(1));
      expect(controller.battleHistory, isEmpty);
      expect(
        await gateway.getDocument(path: 'users/$uid', authenticatedUid: uid),
        isNull,
      );
      expect(
        await gateway.getCollection(
          collectionPath: 'users/$uid/cards',
          authenticatedUid: uid,
        ),
        isEmpty,
      );
      expect(
        await gateway.getCollection(
          collectionPath: 'users/$uid/battles',
          authenticatedUid: uid,
        ),
        isEmpty,
      );
    });

    test(
        'initializeSession restores remembered user, signs out when Remember Me is false, and supports rename/reset/clear cache',
        () async {
      final prefsStore = InMemoryAccountPreferencesStore();
      final auth1 = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'usr_google_123',
          email: 'saved@photalchemy.io',
          displayName: 'Saved Alchemist',
          isAnonymous: false,
        ),
      );
      final controller1 = AppController(
        authRepository: auth1,
        preferencesStore: prefsStore,
      );
      addTearDown(controller1.dispose);

      await controller1.initializeSession();
      expect(controller1.isAuthenticated, isTrue);
      expect(controller1.userEmail, 'saved@photalchemy.io');
      expect(controller1.rememberedEmail, 'saved@photalchemy.io');

      await controller1.updateDisplayName('Grand Mage');
      expect(controller1.displayName, 'Grand Mage');

      await controller1.sendPasswordResetEmail('saved@photalchemy.io');
      expect(controller1.authErrorMessage, isNull);

      await controller1.setSkipOpeningSequence(true);
      expect(controller1.skipOpeningSequence, isTrue);

      await controller1.toggleLocationOptOut(false);
      await controller1.captureAndTransmute();
      expect(controller1.currentCellCaptures, 1);

      await controller1.clearLocalData();
      expect(controller1.currentCellCaptures, 0);
      expect(controller1.rememberedEmail, isNull);

      await controller1.setRememberMe(false);
      expect(controller1.rememberMe, isFalse);

      // Re-initialize with same persisted preferences (rememberMe == false) -> signs out.
      final auth2 = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'usr_google_123',
          email: 'saved@photalchemy.io',
          displayName: 'Saved Alchemist',
          isAnonymous: false,
        ),
      );
      final controller2 = AppController(
        authRepository: auth2,
        preferencesStore: prefsStore,
      );
      addTearDown(controller2.dispose);

      await controller2.initializeSession();
      expect(controller2.isAuthenticated, isFalse);
      expect(auth2.currentUser, isNull);
    });

    test(
        'deleteCardFromCollection deletes minted card from Firestore while protecting starter-ember',
        () async {
      final auth = MockAuthRepository();
      final gateway = RuleEnforcingInMemoryFirestoreGateway();
      final cardsRepo = FirestoreCardRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final profileRepo = FirestoreProfileRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );

      final controller = AppController(
        authRepository: auth,
        cardRepository: cardsRepo,
        profileRepository: profileRepo,
      );
      addTearDown(controller.dispose);

      await controller.signInWithGoogle();
      await controller.captureAndTransmute();
      expect(controller.collection.any((c) => c.id == 'card-2'), isTrue);
      expect(
          await cardsRepo.getCards(userId: controller.userId!), hasLength(1));

      // Starter card is protected
      await controller.deleteCardFromCollection('starter-ember');
      expect(
        controller.collection.any((c) => c.id == 'starter-ember'),
        isTrue,
      );

      // Minted card can be dismantled
      await controller.deleteCardFromCollection('card-2');
      expect(controller.collection.any((c) => c.id == 'card-2'), isFalse);
      expect(await cardsRepo.getCards(userId: controller.userId!), isEmpty);
    });

    test(
        'playerActionRarities upgrades with owned cards and activeEnemyRarity tracks mission',
        () async {
      final auth = MockAuthRepository();
      final gateway = RuleEnforcingInMemoryFirestoreGateway();
      final cardsRepo = FirestoreCardRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final profileRepo = FirestoreProfileRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final controller = AppController(
        authRepository: auth,
        cardRepository: cardsRepo,
        profileRepository: profileRepo,
      );
      addTearDown(controller.dispose);

      // Default hand rarities start at Common across all 4 types.
      expect(
        controller.playerActionRarities,
        equals({
          CardType.attack: CardRarity.common,
          CardType.defense: CardRarity.common,
          CardType.stun: CardRarity.common,
          CardType.reflect: CardRarity.common,
        }),
      );
      expect(controller.activeEnemyRarity, CardRarity.common);

      // Selecting each mission updates activeEnemyRarity to mission.enemyRarity.
      for (final mission in DungeonMission.all) {
        controller.startMission(mission);
        expect(controller.activeEnemyRarity, mission.enemyRarity);
      }

      // Persisting higher-rarity cards upgrades corresponding player hand slots.
      await controller.signInWithGoogle();
      await cardsRepo.saveCard(
        userId: controller.userId!,
        card: GameCard(
          id: 'card-rare-shield',
          ownerId: controller.userId!,
          type: CardType.defense,
          rarity: CardRarity.rare,
          stats: const CardStats(strength: 7),
          generationVersion: 'yolo-v1',
        ),
      );
      await cardsRepo.saveCard(
        userId: controller.userId!,
        card: GameCard(
          id: 'card-epic-strike',
          ownerId: controller.userId!,
          type: CardType.attack,
          rarity: CardRarity.epic,
          stats: const CardStats(strength: 9),
          generationVersion: 'yolo-v1',
        ),
      );
      await controller.reloadCollection();

      expect(controller.playerActionRarities[CardType.attack], CardRarity.epic);
      expect(
          controller.playerActionRarities[CardType.defense], CardRarity.rare);
      expect(controller.playerActionRarities[CardType.stun], CardRarity.common);
      expect(
        controller.playerActionRarities[CardType.reflect],
        CardRarity.common,
      );
    });

    test(
        'enforces runtime permission service responses for camera, coarse location, and notifications',
        () async {
      final permissions = _ControllablePermissionService()
        ..cameraGranted = false
        ..locationGranted = false
        ..notificationsGranted = false;

      final controller = AppController(permissionService: permissions);
      addTearDown(controller.dispose);
      final messages = <String>[];
      final sub = controller.messages.listen(messages.add);
      addTearDown(sub.cancel);

      // Denying OS camera permission blocks capture and flips hasCameraPermission.
      await controller.captureAndTransmute();
      await Future<void>.delayed(Duration.zero);
      expect(controller.hasCameraPermission, isFalse);
      expect(controller.collection, hasLength(1));
      expect(
        messages.any((m) => m.contains('Camera permission')),
        isTrue,
      );

      // Retrying while denied falls back to app settings, and granting restores capture.
      await controller.requestCameraPermission();
      expect(permissions.openedSettingsCount, 1);
      permissions.cameraGranted = true;
      await controller.requestCameraPermission();
      expect(controller.hasCameraPermission, isTrue);

      // Denying OS coarse location permission keeps KVKK privacy fallback mode.
      await controller.toggleLocationOptOut(false);
      await Future<void>.delayed(Duration.zero);
      expect(controller.locationPermission, isNot(LocationPermission.granted));
      expect(
        messages.any((m) => m.contains('Location permission denied')),
        isTrue,
      );

      // Denying OS notification permission prevents enabling notifications.
      await controller.signInWithGoogle();
      await controller.toggleNotifications(true);
      await Future<void>.delayed(Duration.zero);
      expect(controller.notificationsEnabled, isFalse);
      expect(
        messages.any((m) => m.contains('Notification permission denied')),
        isTrue,
      );
    });

    test(
        'persists guest-brewed cards locally across restarts and migrates them on sign-in',
        () async {
      final localCardStore = InMemoryLocalCardStore();
      final controller1 = AppController(localCardStore: localCardStore);
      addTearDown(controller1.dispose);

      await controller1.initializeSession();
      await controller1.captureAndTransmute();
      await controller1.captureAndTransmute();
      expect(controller1.isAuthenticated, isFalse);
      expect(controller1.collection, hasLength(3)); // starter + 2 brewed

      // Simulate cold restart before signing in: local store restores both brewed cards.
      final auth = MockAuthRepository();
      final gateway = RuleEnforcingInMemoryFirestoreGateway();
      final cardsRepo = FirestoreCardRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final profileRepo = FirestoreProfileRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final controller2 = AppController(
        authRepository: auth,
        cardRepository: cardsRepo,
        profileRepository: profileRepo,
        localCardStore: localCardStore,
      );
      addTearDown(controller2.dispose);

      await controller2.initializeSession();
      expect(controller2.isAuthenticated, isFalse);
      expect(controller2.collection, hasLength(3));

      // Signing in migrates both local guest cards into Firestore and clears local store.
      await controller2.signInWithGoogle();
      expect(controller2.isAuthenticated, isTrue);
      expect(controller2.collection, hasLength(3));
      expect(
          await cardsRepo.getCards(userId: controller2.userId!), hasLength(2));
      expect(await localCardStore.loadCards(), isEmpty);
    });

    test(
        'preserves failed guest cards in local store when migration upload fails',
        () async {
      final localCardStore = InMemoryLocalCardStore();
      final controller1 = AppController(localCardStore: localCardStore);
      addTearDown(controller1.dispose);

      await controller1.initializeSession();
      await controller1.captureAndTransmute();
      final firstGuestCardId = controller1.collection.first.id;
      await controller1.captureAndTransmute();
      expect(controller1.collection, hasLength(3));

      final auth = MockAuthRepository();
      final gateway = RuleEnforcingInMemoryFirestoreGateway();
      final innerRepo = FirestoreCardRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final failingOnceRepo = _FailingOnceCardRepository(innerRepo);
      final profileRepo = FirestoreProfileRepository(
        gateway: gateway,
        authenticatedUidProvider: () => auth.currentUser?.id,
      );
      final controller2 = AppController(
        authRepository: auth,
        cardRepository: failingOnceRepo,
        profileRepository: profileRepo,
        localCardStore: localCardStore,
      );
      addTearDown(controller2.dispose);

      await controller2.initializeSession();
      await controller2.signInWithGoogle();

      expect(
        await innerRepo.getCards(userId: controller2.userId!),
        hasLength(1),
      );
      final remainingLocalCards = await localCardStore.loadCards();
      expect(remainingLocalCards, hasLength(1));
      expect(remainingLocalCards.single.id, firstGuestCardId);
    });

    test(
        '3-stage battle flow tracks stage, team actions, and rarities from selected deck cards',
        () async {
      final controller = AppController();
      addTearDown(controller.dispose);

      expect(controller.battleStage, BattleFlowStage.enemySelect);

      // Brew 3 more cards so collection has 4+ cards.
      await controller.captureAndTransmute();
      await controller.captureAndTransmute();
      await controller.captureAndTransmute();

      final mission = DungeonMission.all[1]; // Iron Gatekeeper
      controller.selectMissionForTeam(mission);
      expect(controller.battleStage, BattleFlowStage.teamSelect);
      expect(controller.pendingMission?.id, mission.id);

      final customTeam = controller.collection.take(4).toList();
      controller.startBattleWithTeam(mission, customTeam);
      expect(controller.battleStage, BattleFlowStage.fighting);
      expect(controller.activeEnemyName, mission.enemyName);
      expect(controller.playerActions, hasLength(customTeam.length));
      for (var i = 0; i < customTeam.length; i++) {
        expect(controller.playerActions[i].id, customTeam[i].id);
        expect(controller.playerActions[i].cardType, customTeam[i].type);
        expect(
          controller.playerActions[i].strength,
          customTeam[i].stats.strength,
        );
        expect(
          controller.playerActionRaritiesById[customTeam[i].id],
          customTeam[i].rarity,
        );
      }

      controller.openEnemySelect();
      expect(controller.battleStage, BattleFlowStage.enemySelect);
      expect(controller.pendingMission, isNull);
    });

    test(
        'playBattleSkill gives card specials a 2-turn cooldown across team switches',
        () async {
      final controller = AppController();
      addTearDown(controller.dispose);

      await controller.captureAndTransmute();
      await controller.captureAndTransmute();
      await controller.captureAndTransmute();

      final team = controller.collection.take(4).toList();
      final mission = DungeonMission.all.first;
      controller.startBattleWithTeam(mission, team);

      expect(controller.activeBattleTeam, hasLength(4));
      expect(controller.activeBattleCardIndex, 0);
      expect(controller.activeBattleCard.id, team[0].id);
      expect(controller.activeCardSkills, hasLength(3));

      // Use Card 0's card-specific special skill -> sets 2-turn recharge.
      final card0Special = controller.activeCardSkills[2];
      await controller.playBattleSkill(card0Special);
      expect(controller.battleState.turnNumber, 2);
      expect(controller.activeCardSpecialCooldown, 2);

      // Re-using Card 0's special while recharging does not advance turn.
      await controller.playBattleSkill(card0Special);
      expect(controller.battleState.turnNumber, 2);

      // Switching to Card 1 updates active card and allows its special immediately.
      controller.selectActiveBattleCard(1);
      expect(controller.activeBattleCardIndex, 1);
      expect(controller.activeBattleCard.id, team[1].id);
      expect(controller.activeCardSpecialCooldown, 0);

      await controller.playBattleSkill(controller.activeCardSkills[0]);
      expect(controller.battleState.turnNumber, 3);
      expect(controller.specialCooldownFor(team[0].id), 1);

      controller.selectActiveBattleCard(0);
      await controller.playBattleSkill(card0Special);
      expect(controller.battleState.turnNumber, 3);

      controller.selectActiveBattleCard(1);
      await controller.playBattleSkill(controller.activeCardSkills[1]);
      expect(controller.battleState.turnNumber, 4);
      // Card 0's special recharges after two turns have elapsed.
      expect(controller.specialCooldownFor(team[0].id), 0);
    });

    test('enemy stun has a cooldown and cannot lock out repeated turns',
        () async {
      final controller = AppController(
        enemyPolicy: _StunningEnemyPolicy(),
      );
      addTearDown(controller.dispose);

      final mission = DungeonMission.all[2];
      controller.startBattleWithTeam(mission, [controller.collection.first]);
      final attack = controller.activeCardSkills.first.action;

      await controller.playBattleTurn(attack);
      expect(controller.battleState.player.isStunned, isTrue);

      await controller.playBattleTurn(attack);
      expect(controller.battleState.player.isStunned, isFalse);
      expect(
        controller.battleState.history.last.enemyAction?.cardType,
        CardType.attack,
      );

      await controller.playBattleTurn(attack);
      expect(controller.battleState.history.last.playerAction, attack);
    });

    test('switching active cards consumes a turn and lets the enemy act',
        () async {
      final controller = AppController();
      addTearDown(controller.dispose);

      await controller.captureAndTransmute();
      await controller.captureAndTransmute();
      await controller.captureAndTransmute();

      final team = controller.collection.take(4).toList();
      controller.startBattleWithTeam(DungeonMission.all.first, team);

      await controller.switchActiveBattleCard(1);

      expect(controller.activeBattleCardIndex, 1);
      expect(controller.battleState.turnNumber, 2);
      expect(controller.battleState.history.last.playerAction, isNull);
      expect(controller.battleState.history.last.enemyAction, isNotNull);
    });

    test('each team card keeps its own HP when switching away and back',
        () async {
      final controller = AppController(
        enemyPolicy: _AttackingEnemyPolicy(),
      );
      addTearDown(controller.dispose);

      await controller.captureAndTransmute();
      await controller.captureAndTransmute();
      await controller.captureAndTransmute();

      final team = controller.collection.take(4).toList();
      controller.startBattleWithTeam(DungeonMission.all.first, team);

      await controller.playBattleSkill(controller.activeCardSkills[0]);
      expect(controller.battleTeamCombatants[team[0].id]?.hp, 7);
      expect(controller.battleTeamCombatants[team[1].id]?.hp, 10);

      await controller.switchActiveBattleCard(1);
      expect(controller.activeBattleCombatant.hp, 7);

      await controller.switchActiveBattleCard(0);
      expect(controller.activeBattleCombatant.hp, 4);
      expect(controller.battleTeamCombatants[team[1].id]?.hp, 7);
    });

    test('enemy has four separate HP pools and advances after a knockout',
        () async {
      final controller = AppController(
        enemyPolicy: _AttackingEnemyPolicy(),
      );
      addTearDown(controller.dispose);

      final mission = DungeonMission.all.first;
      controller.startBattleWithTeam(mission, [controller.collection.first]);

      final enemyTeam = controller.enemyTeamCards;
      expect(enemyTeam, hasLength(4));
      expect(enemyTeam.map((card) => card.type).toSet(), hasLength(4));
      expect(
        controller.enemyTeamCombatants.values
            .every((combatant) => combatant.maxHp == mission.enemyMaxHp),
        isTrue,
      );

      final firstEnemyId = controller.activeEnemyCard.id;
      await controller.playBattleTurn(
        LegalEnemyAction(
          id: 'player-hit-1',
          cardType: CardType.attack,
          strength: 6,
          effectDescription: 'Deal 6 damage',
        ),
      );
      expect(controller.enemyTeamCombatants[firstEnemyId]?.hp, 4);

      await controller.playBattleTurn(
        LegalEnemyAction(
          id: 'player-hit-2',
          cardType: CardType.attack,
          strength: 4,
          effectDescription: 'Deal 4 damage',
        ),
      );

      expect(controller.enemyTeamCombatants[firstEnemyId]?.hp, 0);
      expect(controller.activeEnemyCardIndex, 1);
      expect(controller.activeEnemyCard.id, enemyTeam[1].id);
      expect(controller.battleState.enemy.hp, mission.enemyMaxHp);
      expect(
        controller.enemyTeamCombatants[enemyTeam[1].id]?.hp,
        mission.enemyMaxHp,
      );
      expect(controller.battleState.isGameOver, isFalse);

      await controller.playBattleTurn(
        LegalEnemyAction(
          id: 'player-hit-3',
          cardType: CardType.attack,
          strength: 3,
          effectDescription: 'Deal 3 damage',
        ),
      );
      expect(controller.battleState.enemy.hp, mission.enemyMaxHp - 3);
      expect(
        controller.enemyTeamCombatants[enemyTeam[1].id]?.hp,
        mission.enemyMaxHp - 3,
      );
    });

    test('a defeated card can be benched while living teammates keep fighting',
        () async {
      final controller = AppController(
        enemyPolicy: _AttackingEnemyPolicy(),
      );
      addTearDown(controller.dispose);

      await controller.captureAndTransmute();
      await controller.captureAndTransmute();
      await controller.captureAndTransmute();

      final team = controller.collection.take(4).toList();
      controller.startBattleWithTeam(DungeonMission.all.first, team);

      for (var turn = 0; turn < 7; turn++) {
        await controller.switchActiveBattleCard(turn.isEven ? 1 : 0);
      }

      expect(controller.activeBattleCardIndex, 1);
      expect(controller.activeBattleCombatant.isDefeated, isTrue);
      expect(controller.battleState.isGameOver, isFalse);

      await controller.switchActiveBattleCard(2);
      expect(controller.activeBattleCardIndex, 2);
      expect(controller.activeBattleCombatant.hp, 7);
      expect(controller.battleState.isGameOver, isFalse);

      final turnNumber = controller.battleState.turnNumber;
      await controller.switchActiveBattleCard(1);
      expect(controller.activeBattleCardIndex, 2);
      expect(controller.battleState.turnNumber, turnNumber);
    });

    test('attack and defend cannot be reused in the immediately following turn',
        () async {
      final controller = AppController();
      addTearDown(controller.dispose);

      await controller.captureAndTransmute();
      await controller.captureAndTransmute();
      await controller.captureAndTransmute();

      controller.startBattleWithTeam(
        DungeonMission.all.first,
        controller.collection.take(4).toList(),
      );

      final defend = controller.activeCardSkills[1];
      await controller.playBattleSkill(defend);
      expect(controller.battleState.turnNumber, 2);
      expect(controller.activeCardDefendCooldown, 1);

      await controller.playBattleSkill(defend);
      expect(controller.battleState.turnNumber, 2);
      expect(controller.activeCardDefendCooldown, 1);

      controller.selectActiveBattleCard(1);
      expect(controller.activeCardDefendCooldown, 0);
      await controller.playBattleSkill(controller.activeCardSkills[1]);
      expect(controller.battleState.turnNumber, 3);
      expect(controller.activeCardDefendCooldown, 1);

      controller.selectActiveBattleCard(0);
      expect(controller.activeCardDefendCooldown, 0);

      final attack = controller.activeCardSkills[0];
      await controller.playBattleSkill(attack);
      expect(controller.battleState.turnNumber, 4);
      expect(controller.activeCardDefendCooldown, 0);
      expect(controller.activeCardAttackCooldown, 1);

      await controller.playBattleSkill(attack);
      expect(controller.battleState.turnNumber, 4);

      await controller.playBattleSkill(controller.activeCardSkills[1]);
      expect(controller.battleState.turnNumber, 5);
      expect(controller.activeCardAttackCooldown, 0);
    });
  });
}
