import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:photalchemy/app/app.dart';
import 'package:photalchemy/app/app_controller.dart';
import 'package:photalchemy/core/storage/cloud_firestore_gateway.dart';
import 'package:photalchemy/features/auth/data/firebase_auth_repository.dart';
import 'package:photalchemy/features/auth/domain/battle_history_repository.dart';
import 'package:photalchemy/features/auth/domain/profile_repository.dart';
import 'package:photalchemy/features/camera/photo_capture_service.dart';
import 'package:photalchemy/features/cards/data/firestore_card_repository.dart';
import 'package:photalchemy/features/cards/data/onnx_rarity_score_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final onnxRarityScorer = OnnxRarityScoreService();
  final photoCaptureService = DevicePhotoCaptureService();

  AppController controller;
  try {
    await Firebase.initializeApp();
    final authRepository = FirebaseAuthRepository();
    final firestoreGateway = CloudFirestoreGateway();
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
    );
  } catch (_) {
    // When running without platform google-services.json, fall back cleanly to
    // rule-enforcing in-memory storage while keeping live camera/gallery & ONNX.
    controller = AppController(
      photoCaptureService: photoCaptureService,
      rarityScoreService: onnxRarityScorer,
    );
  }

  runApp(PhotalchemyApp(controller: controller));
}
