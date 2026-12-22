import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:photalchemy/app/app.dart';
import 'package:photalchemy/app/app_controller.dart';
import 'package:photalchemy/core/permissions/runtime_permission_service.dart';
import 'package:photalchemy/core/storage/cloud_firestore_gateway.dart';
import 'package:photalchemy/features/auth/data/firebase_auth_repository.dart';
import 'package:photalchemy/features/auth/domain/account_preferences_store.dart';
import 'package:photalchemy/features/auth/domain/battle_history_repository.dart';
import 'package:photalchemy/features/auth/domain/profile_repository.dart';
import 'package:photalchemy/features/battle/data/firebase_ai_enemy_client.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/battle/domain/tool_calling_enemy_policy.dart';
import 'package:photalchemy/features/camera/photo_capture_service.dart';
import 'package:photalchemy/features/cards/data/firestore_card_repository.dart';
import 'package:photalchemy/features/cards/data/onnx_rarity_score_service.dart';
import 'package:photalchemy/features/cards/domain/local_card_store.dart';
import 'package:photalchemy/features/exploration/data/geolocator_location_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final onnxRarityScorer = OnnxRarityScoreService();
  final photoCaptureService = DevicePhotoCaptureService();
  final appFilesDir = await resolveAppFilesDir();
  final preferencesStore = FileAccountPreferencesStore(
    filePath:
        appFilesDir != null ? '$appFilesDir/photalchemy_prefs.json' : null,
  );
  final localCardStore = FileLocalCardStore(
    filePath: appFilesDir != null
        ? '$appFilesDir/photalchemy_guest_cards.json'
        : null,
  );

  AppController controller;
  try {
    await Firebase.initializeApp();
    final authRepository = FirebaseAuthRepository();
    final firestoreGateway = CloudFirestoreGateway();
    final enemyPolicy = SafeFallbackEnemyPolicy(
      primaryPolicy: ToolCallingEnemyPolicy(
        modelClient: FirebaseAiToolCallingClient(),
      ),
      fallbackPolicy: const HeuristicEnemyPolicy(),
      timeout: const Duration(milliseconds: 4000),
    );
    controller = AppController(
      authRepository: authRepository,
      cardRepository: FirestoreCardRepository(
        gateway: firestoreGateway,
        authenticatedUidProvider: () => authRepository.currentUser?.id,
      ),
      profileRepository: FirestoreProfileRepository(
        gateway: firestoreGateway,
        authenticatedUidProvider: () => authRepository.currentUser?.id,
      ),
      battleHistoryRepository: FirestoreBattleHistoryRepository(
        gateway: firestoreGateway,
        authenticatedUidProvider: () => authRepository.currentUser?.id,
      ),
      photoCaptureService: photoCaptureService,
      rarityScoreService: onnxRarityScorer,
      preferencesStore: preferencesStore,
      localCardStore: localCardStore,
      locationService: GeolocatorLocationService(),
      permissionService: const MethodChannelPermissionService(),
      enemyPolicy: enemyPolicy,
    );
  } catch (_) {
    // When running without platform google-services.json, fall back cleanly to
    // rule-enforcing in-memory storage while keeping live camera/gallery & ONNX.
    controller = AppController(
      photoCaptureService: photoCaptureService,
      rarityScoreService: onnxRarityScorer,
      preferencesStore: preferencesStore,
      localCardStore: localCardStore,
      locationService: GeolocatorLocationService(),
      permissionService: const MethodChannelPermissionService(),
    );
  }

  await controller.initializeSession();
  runApp(
    PhotalchemyApp(
      controller: controller,
      requireAccountOnLaunch: true,
    ),
  );
}
