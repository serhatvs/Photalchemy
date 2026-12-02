import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/app/app_controller.dart';
import 'package:photalchemy/core/notifications/notification_service.dart';
import 'package:photalchemy/core/storage/firestore_gateway.dart';
import 'package:photalchemy/features/auth/domain/auth_repository.dart';
import 'package:photalchemy/features/auth/domain/profile_repository.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/camera/photo_capture_service.dart';
import 'package:photalchemy/features/cards/data/firestore_card_repository.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/exploration/domain/rarity_policy.dart';

class _HangingEnemyPolicy implements EnemyPolicy {
  @override
  Future<String> chooseAction(EnemyObservation observation) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return observation.legalActions.first.id;
  }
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
  });
}
