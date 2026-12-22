import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:photalchemy/core/notifications/notification_service.dart';
import 'package:photalchemy/core/permissions/runtime_permission_service.dart';
import 'package:photalchemy/core/storage/firestore_gateway.dart';
import 'package:photalchemy/features/auth/domain/account_preferences_store.dart';
import 'package:photalchemy/features/auth/domain/auth_repository.dart';
import 'package:photalchemy/features/auth/domain/battle_history_repository.dart';
import 'package:photalchemy/features/auth/domain/profile_repository.dart';
import 'package:photalchemy/features/battle/domain/battle_engine.dart';
import 'package:photalchemy/features/battle/domain/card_skill.dart';
import 'package:photalchemy/features/battle/domain/dungeon_mission.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/camera/photo_capture_service.dart';
import 'package:photalchemy/features/cards/data/firestore_card_repository.dart';
import 'package:photalchemy/features/cards/domain/card_generator.dart';
import 'package:photalchemy/features/cards/domain/card_repository.dart';
import 'package:photalchemy/features/cards/domain/color_feature_extractor.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/cards/domain/local_card_store.dart';
import 'package:photalchemy/features/cards/domain/rarity_score_service.dart';
import 'package:photalchemy/features/exploration/domain/location_service.dart';
import 'package:photalchemy/features/exploration/domain/rarity_policy.dart';

/// Three-stage navigation flow inside the Battle section: pick an enemy,
/// pick a squad of 1-4 cards from the deck, then fight.
enum BattleFlowStage { enemySelect, teamSelect, fighting }

/// Application-wide state controller decoupling Photalchemy UI screens from
/// domain engines, repository persistence, ONNX inference, and notifications.
class AppController extends ChangeNotifier {
  AppController({
    AuthRepository? authRepository,
    CardRepository? cardRepository,
    ProfileRepository? profileRepository,
    BattleHistoryRepository? battleHistoryRepository,
    NotificationService? notificationService,
    AccountPreferencesStore? preferencesStore,
    LocalCardStore? localCardStore,
    LocationService? locationService,
    PhotoCaptureService? photoCaptureService,
    RarityScoreService rarityScoreService =
        const ColorBaselineRarityScoreService(),
    CardGenerator cardGenerator = const CardGenerator(),
    ColorFeatureExtractor colorExtractor = const ColorFeatureExtractor(),
    RarityPolicy rarityPolicy = const RarityPolicy(),
    BattleEngine battleEngine = const BattleEngine(),
    EnemyPolicy? enemyPolicy,
    CoarseLocation? demoLocation,
    RuntimePermissionService permissionService =
        const AlwaysGrantPermissionService(),
  })  : _photoCaptureService =
            photoCaptureService ?? SimulatedPhotoCaptureService(),
        _rarityScoreService = rarityScoreService,
        _cardGenerator = cardGenerator,
        _colorExtractor = colorExtractor,
        _rarityPolicy = rarityPolicy,
        _battleEngine = battleEngine,
        _permissionService = permissionService,
        _preferencesStore =
            preferencesStore ?? InMemoryAccountPreferencesStore(),
        _localCardStore = localCardStore,
        _locationService = locationService ??
            SimulatedLocationService(
              initialLocation: demoLocation,
            ) {
    final gateway = RuleEnforcingInMemoryFirestoreGateway();
    _authRepository = authRepository ?? MockAuthRepository();
    _cardRepository = cardRepository ??
        FirestoreCardRepository(
          gateway: gateway,
          authenticatedUidProvider: () => _authRepository.currentUser?.id,
        );
    _profileRepository = profileRepository ??
        FirestoreProfileRepository(
          gateway: gateway,
          authenticatedUidProvider: () => _authRepository.currentUser?.id,
        );
    _battleHistoryRepository = battleHistoryRepository ??
        FirestoreBattleHistoryRepository(
          gateway: gateway,
          authenticatedUidProvider: () => _authRepository.currentUser?.id,
        );
    _notificationService = notificationService ?? MockFcmNotificationService();
    _enemyPolicy = enemyPolicy ??
        SafeFallbackEnemyPolicy(
          primaryPolicy: const HeuristicEnemyPolicy(),
        );
    _initializeEnemyTeam(DungeonMission.all.first);

    _notificationSub = _notificationService.onNotification.listen((msg) {
      _emitMessage('FCM [${msg.topic}]: ${msg.title} — ${msg.body}');
    });
  }

  void _advanceEnemyStunCooldowns() {
    final updated = <String, int>{};
    for (final entry in _enemyStunCooldowns.entries) {
      final remaining = entry.value - 1;
      if (remaining > 0) {
        updated[entry.key] = remaining;
      }
    }
    _enemyStunCooldowns
      ..clear()
      ..addAll(updated);
  }

  void _ensureTeamCombatants() {
    final activeId = activeBattleCard.id;
    for (final card in activeBattleTeam) {
      _teamCombatants.putIfAbsent(
        card.id,
        () =>
            card.id == activeId ? _battleState.player : _healthyPlayerCombatant,
      );
    }
  }

  void _initializeTeamCombatants(Iterable<GameCard> team) {
    _teamCombatants
      ..clear()
      ..addEntries(
        team.map(
          (card) => MapEntry(card.id, _healthyPlayerCombatant),
        ),
      );
  }

  void _initializeEnemyTeam(DungeonMission mission) {
    _enemyTeamCards
      ..clear()
      ..addAll(_createEnemyTeam(mission));
    _enemyTeamCombatants
      ..clear()
      ..addEntries(
        _enemyTeamCards.map(
          (card) => MapEntry(
            card.id,
            BattleCombatant(
              hp: mission.enemyMaxHp,
              maxHp: mission.enemyMaxHp,
              shield: 0,
              isStunned: false,
            ),
          ),
        ),
      );
    _activeEnemyTeamIndex = 0;
    _enemyStunCooldowns.clear();
  }

  static List<GameCard> _createEnemyTeam(DungeonMission mission) {
    final types = [
      mission.enemySignatureType,
      ...CardType.values.where((type) => type != mission.enemySignatureType),
    ];
    return types.map((type) {
      final strength = switch (type) {
        CardType.attack || CardType.defense => 4,
        CardType.stun || CardType.reflect => 3,
      };
      return GameCard(
        id: 'enemy-${mission.id}-${type.name}',
        ownerId: 'enemy-${mission.id}',
        type: type,
        rarity: mission.enemyRarity,
        stats: CardStats(strength: strength),
        generationVersion: 'enemy-v1',
      );
    }).toList();
  }

  static int _remainingTeamHp(
    Iterable<GameCard> cards,
    Map<String, BattleCombatant> combatants,
  ) =>
      cards.fold(
        0,
        (total, card) => total + (combatants[card.id]?.hp ?? 0),
      );

  static final GameCard starterCard = GameCard(
    id: 'starter-ember',
    ownerId: 'player',
    type: CardType.attack,
    rarity: CardRarity.common,
    stats: const CardStats(strength: 4),
    generationVersion: 'color-v0',
  );

  static BattleState _initialBattleState({int enemyMaxHp = 10}) => BattleState(
        turnNumber: 1,
        player: const BattleCombatant(
          hp: 10,
          maxHp: 10,
          shield: 0,
          isStunned: false,
        ),
        enemy: BattleCombatant(
          hp: enemyMaxHp,
          maxHp: enemyMaxHp,
          shield: 0,
          isStunned: false,
        ),
      );

  static const BattleCombatant _healthyPlayerCombatant = BattleCombatant(
    hp: 10,
    maxHp: 10,
    shield: 0,
    isStunned: false,
  );

  late final AuthRepository _authRepository;
  late final CardRepository _cardRepository;
  late final ProfileRepository _profileRepository;
  late final BattleHistoryRepository _battleHistoryRepository;
  late final NotificationService _notificationService;
  late final EnemyPolicy _enemyPolicy;
  final PhotoCaptureService _photoCaptureService;
  final RarityScoreService _rarityScoreService;
  final CardGenerator _cardGenerator;
  final ColorFeatureExtractor _colorExtractor;
  final RarityPolicy _rarityPolicy;
  final BattleEngine _battleEngine;
  final RuntimePermissionService _permissionService;
  final AccountPreferencesStore _preferencesStore;
  final LocalCardStore? _localCardStore;
  final LocationService _locationService;

  final StreamController<String> _messageController =
      StreamController<String>.broadcast();
  StreamSubscription<GameNotification>? _notificationSub;

  int _selectedIndex = 0;
  bool _hasCameraPermission = true;

  /// Strictly local in-app cell counters (KVKK: never persisted to Firestore).
  Map<String, int> _localCellCaptureCounts = {};

  bool _isAuthenticated = false;
  bool _isAuthBusy = false;
  String? _userId;
  String? _userEmail;
  String? _displayName;
  bool _notificationsEnabled = false;
  AccountPreferences _preferences = const AccountPreferences();

  bool _isCollectionLoading = false;
  String? _collectionErrorMessage;
  final List<GameCard> _collection = [starterCard];
  final List<BattleHistoryRecord> _battleHistory = [];
  int _mintCounter = 1;
  int _battleCounter = 0;

  RarityEvaluation? _lastRarityEvaluation;
  PhotoSourceType? _lastPhotoSource;
  GameCard? _lastMintedCard;
  int _brewSequenceId = 0;
  bool _isCapturingPhoto = false;

  String? _authErrorMessage;

  BattleFlowStage _battleStage = BattleFlowStage.enemySelect;
  DungeonMission? _pendingMission;
  DungeonMission? _activeMission;
  final List<GameCard> _selectedBattleTeam = [];
  int _activeTeamIndex = 0;
  final Map<String, BattleCombatant> _teamCombatants = {};
  final List<GameCard> _enemyTeamCards = [];
  final Map<String, BattleCombatant> _enemyTeamCombatants = {};
  int _activeEnemyTeamIndex = 0;
  final Map<String, Map<BattleSkillSlot, int>> _basicSkillCooldowns = {};
  final Map<String, int> _specialCooldowns = {};
  final Map<String, int> _enemyStunCooldowns = {};
  final Set<String> _clearedMissionIds = {};
  BattleState _battleState = _initialBattleState();
  bool _isResolvingTurn = false;
  String? _lastTurnSummary;

  static final List<GameCard> _defaultFallbackTeam = [
    starterCard,
    GameCard(
      id: 'default-warden',
      ownerId: 'player',
      type: CardType.defense,
      rarity: CardRarity.common,
      stats: const CardStats(strength: 3),
      generationVersion: 'color-v0',
    ),
    GameCard(
      id: 'default-flare',
      ownerId: 'player',
      type: CardType.stun,
      rarity: CardRarity.common,
      stats: const CardStats(strength: 2),
      generationVersion: 'color-v0',
    ),
    GameCard(
      id: 'default-mirage',
      ownerId: 'player',
      type: CardType.reflect,
      rarity: CardRarity.common,
      stats: const CardStats(strength: 3),
      generationVersion: 'color-v0',
    ),
  ];

  final List<LegalEnemyAction> _defaultPlayerActions = [
    LegalEnemyAction(
      id: 'slash',
      cardType: CardType.attack,
      strength: 4,
      effectDescription: 'Deal 4 damage',
    ),
    LegalEnemyAction(
      id: 'guard',
      cardType: CardType.defense,
      strength: 3,
      effectDescription: 'Gain 3 shield',
    ),
    LegalEnemyAction(
      id: 'stun-blast',
      cardType: CardType.stun,
      strength: 2,
      effectDescription: 'Stun opponent for 1 turn',
    ),
    LegalEnemyAction(
      id: 'mirror-ward',
      cardType: CardType.reflect,
      strength: 3,
      effectDescription: 'Reflect incoming attack',
    ),
  ];

  Stream<String> get messages => _messageController.stream;
  int get selectedIndex => _selectedIndex;
  bool get hasCameraPermission => _hasCameraPermission;
  LocationPermission get locationPermission => _locationService.permission;
  CoarseLocation? get currentLocation => _locationService.currentLocation;
  String get currentCellName => _locationService.currentCellName;
  List<ExplorationCellPreset> get availableCells =>
      _locationService.availableCells;
  int get repeatDecayThreshold => _rarityPolicy.repeatDecayThreshold;
  int get currentCellCaptures {
    final loc = _locationService.currentLocation;
    if (loc == null) return 0;
    return _localCellCaptureCounts[loc.cellKey] ?? 0;
  }

  bool get isCurrentCellDepleted =>
      _locationService.permission == LocationPermission.granted &&
      currentCellCaptures >= _rarityPolicy.repeatDecayThreshold;

  RarityEvaluation? get lastRarityEvaluation => _lastRarityEvaluation;
  PhotoSourceType? get lastPhotoSource => _lastPhotoSource;
  GameCard? get lastMintedCard => _lastMintedCard;
  int get brewSequenceId => _brewSequenceId;
  bool get isCapturingPhoto => _isCapturingPhoto;
  BattleFlowStage get battleStage => _battleStage;
  DungeonMission? get pendingMission => _pendingMission;
  DungeonMission? get activeMission => _activeMission;
  List<GameCard> get selectedBattleTeam =>
      List.unmodifiable(_selectedBattleTeam);
  List<GameCard> get activeBattleTeam => _selectedBattleTeam.isNotEmpty
      ? List.unmodifiable(_selectedBattleTeam)
      : List.unmodifiable(_defaultFallbackTeam);
  int get activeBattleCardIndex =>
      _activeTeamIndex.clamp(0, activeBattleTeam.length - 1);
  GameCard get activeBattleCard => activeBattleTeam[activeBattleCardIndex];
  BattleCombatant get activeBattleCombatant =>
      _teamCombatants[activeBattleCard.id] ?? _battleState.player;
  Map<String, BattleCombatant> get battleTeamCombatants =>
      Map.unmodifiable(_teamCombatants);
  List<BattleCardSkill> get activeCardSkills =>
      BattleCardSkillSet.forCard(activeBattleCard);
  List<GameCard> get enemyTeamCards => List.unmodifiable(_enemyTeamCards);
  Map<String, BattleCombatant> get enemyTeamCombatants =>
      Map.unmodifiable(_enemyTeamCombatants);
  int get activeEnemyCardIndex => _activeEnemyTeamIndex;
  GameCard get activeEnemyCard => _enemyTeamCards[_activeEnemyTeamIndex];
  int get activeCardAttackCooldown =>
      _basicSkillCooldownFor(activeBattleCard.id, BattleSkillSlot.basicAttack);
  int get activeCardDefendCooldown =>
      _basicSkillCooldownFor(activeBattleCard.id, BattleSkillSlot.basicDefend);
  int specialCooldownFor(String cardId) => _specialCooldowns[cardId] ?? 0;
  int get activeCardSpecialCooldown => specialCooldownFor(activeBattleCard.id);
  Set<String> get clearedMissionIds => Set.unmodifiable(_clearedMissionIds);
  String get activeEnemyName => _activeMission?.enemyName ?? 'Enemy Alchemist';
  CardType get activeEnemyCardType => activeEnemyCard.type;
  CardRarity get activeEnemyRarity => activeEnemyCard.rarity;

  /// Highest [CardRarity] owned per [CardType] in the player's collection,
  /// defaulting to [CardRarity.common] when none is owned yet.
  Map<CardType, CardRarity> get playerActionRarities {
    final highest = <CardType, CardRarity>{
      for (final type in CardType.values) type: CardRarity.common,
    };
    for (final card in _collection) {
      final current = highest[card.type] ?? CardRarity.common;
      if (card.rarity.index > current.index) {
        highest[card.type] = card.rarity;
      }
    }
    return Map.unmodifiable(highest);
  }

  bool get isAuthenticated => _isAuthenticated;
  bool get isAuthBusy => _isAuthBusy;
  String? get authErrorMessage => _authErrorMessage;
  String? get userId => _userId;
  String? get userEmail => _userEmail;
  String? get displayName => _displayName;
  bool get notificationsEnabled => _notificationsEnabled;
  bool get rememberMe => _preferences.rememberMe;
  String? get rememberedEmail => _preferences.rememberedEmail;
  bool get skipOpeningSequence => _preferences.skipOpeningSequence;
  bool get isCollectionLoading => _isCollectionLoading;
  String? get collectionErrorMessage => _collectionErrorMessage;
  List<GameCard> get collection => List.unmodifiable(_collection);
  List<BattleHistoryRecord> get battleHistory =>
      List.unmodifiable(_battleHistory);
  int get victoriesCount =>
      _battleHistory.where((b) => b.outcome == BattleOutcome.victory).length;
  int get defeatsCount =>
      _battleHistory.where((b) => b.outcome == BattleOutcome.defeat).length;
  BattleState get battleState => _battleState;
  bool get isResolvingTurn => _isResolvingTurn;
  String? get lastTurnSummary => _lastTurnSummary;

  List<LegalEnemyAction> get playerActions {
    if (_selectedBattleTeam.isEmpty) {
      return List.unmodifiable(_defaultPlayerActions);
    }
    return List.unmodifiable(
      _selectedBattleTeam.map(_cardToBattleAction).toList(),
    );
  }

  Map<String, CardRarity> get playerActionRaritiesById => Map.unmodifiable({
        for (final card in _selectedBattleTeam) card.id: card.rarity,
      });

  static LegalEnemyAction _cardToBattleAction(GameCard card) {
    final String description;
    switch (card.type) {
      case CardType.attack:
        description = 'Deal ${card.stats.strength} damage';
      case CardType.defense:
        description = 'Gain ${card.stats.strength} shield';
      case CardType.stun:
        description = 'Stun opponent for 1 turn';
      case CardType.reflect:
        description = 'Reflect incoming attack';
    }
    return LegalEnemyAction(
      id: card.id,
      cardType: card.type,
      strength: card.stats.strength,
      effectDescription: description,
    );
  }

  void selectTab(int index) {
    if (index == _selectedIndex) return;
    _selectedIndex = index;
    notifyListeners();
  }

  void grantCameraPermission() {
    _hasCameraPermission = true;
    notifyListeners();
  }

  Future<void> requestCameraPermission() async {
    final wasDeniedBefore = !_hasCameraPermission;
    final granted = await _permissionService.requestCameraPermission();
    _hasCameraPermission = granted;
    if (!granted) {
      _emitMessage(
        'Camera permission denied. Allow Camera in app settings or use Pick from Gallery.',
      );
      if (wasDeniedBefore) {
        await _permissionService.openAppSettings();
      }
    }
    notifyListeners();
  }

  void setCameraPermission(bool granted) {
    _hasCameraPermission = granted;
    notifyListeners();
  }

  void setLocationPermission(LocationPermission permission) {
    final service = _locationService;
    if (service is SimulatedLocationService) {
      service.setPermission(permission);
    } else {
      service.setOptOut(permission != LocationPermission.granted);
    }
    notifyListeners();
  }

  Future<void> toggleLocationOptOut(bool optedOut) async {
    if (!optedOut) {
      final runtimePermissionGranted =
          await _permissionService.requestCoarseLocationPermission();
      if (!runtimePermissionGranted) {
        await _locationService.setOptOut(true);
        _emitMessage(
          'Location permission denied — staying in privacy fallback mode.',
        );
        notifyListeners();
        return;
      }

      final locationPermission = await _locationService.requestPermission();
      if (locationPermission != LocationPermission.granted) {
        await _locationService.setOptOut(true);
        _emitMessage(
          'Location unavailable — staying in privacy fallback mode.',
        );
        notifyListeners();
        return;
      }
    }
    await _locationService.setOptOut(optedOut);
    if (!optedOut && _locationService.currentLocation == null) {
      _emitMessage(
        'Could not get a device location — staying in privacy fallback mode.',
      );
    }
    notifyListeners();
  }

  void selectExplorationCell(ExplorationCellPreset preset) {
    _locationService.selectCell(preset);
    notifyListeners();
  }

  /// Captures a live camera photo, extracts color archetype + YOLO `0..100`
  /// visual score, and applies local-only location modifiers if explicitly opted in.
  Future<void> captureAndTransmute() async {
    if (_isCapturingPhoto) return;
    if (!_hasCameraPermission) {
      _emitMessage('Camera permission is required before capturing.');
      return;
    }

    final osGranted = await _permissionService.requestCameraPermission();
    if (!osGranted) {
      _hasCameraPermission = false;
      _emitMessage('Camera permission is required before capturing.');
      notifyListeners();
      return;
    }

    _isCapturingPhoto = true;
    notifyListeners();
    try {
      final frame = await _photoCaptureService.captureFromCamera();
      if (frame == null) return;
      await _transmuteSanitizedFrame(frame);
    } on FormatException catch (e) {
      _emitMessage('Invalid camera image: ${e.message}');
    } catch (e) {
      _emitMessage('Camera capture failed: $e');
    } finally {
      _isCapturingPhoto = false;
      notifyListeners();
    }
  }

  /// Picks a single photo from the gallery, strips EXIF in RAM, and computes
  /// rarity strictly from the pure YOLO `0..100` visual score without querying
  /// location or modifying local exploration cell counters.
  Future<void> pickFromGalleryAndTransmute() async {
    if (_isCapturingPhoto) return;
    _isCapturingPhoto = true;
    notifyListeners();
    try {
      final frame = await _photoCaptureService.pickFromGallery();
      if (frame == null) return;
      await _transmuteSanitizedFrame(frame);
    } on FormatException catch (e) {
      _emitMessage('Invalid gallery image: ${e.message}');
    } catch (e) {
      _emitMessage('Gallery selection failed: $e');
    } finally {
      _isCapturingPhoto = false;
      notifyListeners();
    }
  }

  Future<void> _transmuteSanitizedFrame(CapturedPhotoFrame frame) async {
    final features = _colorExtractor.extractFromBytes(frame.rgbBytes);
    final scoreResult = await _rarityScoreService.scoreRgbFrame(
      rgbBytes: frame.rgbBytes,
      width: frame.width,
      height: frame.height,
      precomputedFeatures: features,
    );

    final existingIds = _collection.map((c) => c.id).toSet();
    do {
      _mintCounter += 1;
    } while (existingIds.contains('card-$_mintCounter'));
    final cardId = 'card-$_mintCounter';
    final ownerId = _isAuthenticated ? (_userId ?? 'player') : 'guest';

    // Gallery selection bypasses location completely (no GPS query, no bonus, no cell count).
    LocationSnapshot? snapshot;
    if (!frame.isFromGallery) {
      snapshot = await _locationService.getCurrentSnapshot();
    }

    final evaluation = _rarityPolicy.evaluateScore(
      visualScore: scoreResult.visualScore,
      permission: snapshot?.permission ?? LocationPermission.denied,
      location: snapshot?.location,
      cellCaptureCounts: _localCellCaptureCounts,
      isFromGallery: frame.isFromGallery,
    );

    final card = _cardGenerator.generate(
      id: cardId,
      ownerId: ownerId,
      features: features,
      rarity: evaluation.rarity,
      generationVersionOverride: scoreResult.modelVersion,
    );

    if (!frame.isFromGallery &&
        snapshot != null &&
        snapshot.isLocationActive &&
        snapshot.location != null) {
      final cellKey = snapshot.location!.cellKey;
      _localCellCaptureCounts[cellKey] =
          (_localCellCaptureCounts[cellKey] ?? 0) + 1;
    }

    // KVKK: Only card game stats are saved to Firestore — NEVER location or photos.
    if (_isAuthenticated && _userId != null) {
      try {
        await _cardRepository.saveCard(userId: _userId!, card: card);
      } on CardRepositoryException catch (e) {
        _emitMessage('Failed to save card: ${e.message}');
        return;
      }
    }

    _lastRarityEvaluation = evaluation;
    _lastPhotoSource = frame.source;
    _lastMintedCard = card;
    _brewSequenceId += 1;
    _collection.insert(0, card);
    _collectionErrorMessage = null;
    if (!_isAuthenticated) {
      await _persistLocalGuestCards();
    }
    notifyListeners();

    final sourceTag = frame.isFromGallery ? 'Gallery' : 'Camera';
    _emitMessage(
      'Synthesized ${card.type.name.toUpperCase()} [${card.rarity.name.toUpperCase()}] card ($cardId) via $sourceTag (Score ${evaluation.finalScore.toStringAsFixed(1)})!',
    );

    if (_notificationsEnabled) {
      if (card.rarity == CardRarity.epic) {
        await _triggerOptInNotification(
          title: 'Epic Card Transmuted!',
          body:
              'You synthesized an EPIC ${card.type.name.toUpperCase()} card ($cardId)!',
        );
      } else if (!frame.isFromGallery && isCurrentCellDepleted) {
        await _triggerOptInNotification(
          title: 'Sector Resonance Depleted',
          body:
              '${_locationService.currentCellName} reached $repeatDecayThreshold/$repeatDecayThreshold captures. Travel to a new cell for rare cards!',
        );
      }
    }
  }

  Future<void> reloadCollection() async {
    if (!_isAuthenticated || _userId == null) {
      _collectionErrorMessage = null;
      notifyListeners();
      return;
    }

    _isCollectionLoading = true;
    _collectionErrorMessage = null;
    notifyListeners();

    try {
      final persisted = await _cardRepository.getCards(userId: _userId!);
      _collection
        ..clear()
        ..addAll(persisted.reversed)
        ..add(starterCard);
      for (final card in persisted) {
        final match = RegExp(r'^card-(\d+)$').firstMatch(card.id);
        if (match != null) {
          final parsed = int.tryParse(match.group(1)!);
          if (parsed != null && parsed > _mintCounter) {
            _mintCounter = parsed;
          }
        }
      }
    } on CardRepositoryException catch (e) {
      _collectionErrorMessage = e.message;
    } finally {
      _isCollectionLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteCardFromCollection(String cardId) async {
    if (cardId == starterCard.id) {
      _emitMessage('The starter Ember card cannot be dismantled.');
      return;
    }
    if (_isAuthenticated && _userId != null) {
      try {
        await _cardRepository.deleteCard(userId: _userId!, cardId: cardId);
      } on CardRepositoryException catch (e) {
        _emitMessage('Failed to dismantle card: ${e.message}');
        return;
      }
    }
    _collection.removeWhere((c) => c.id == cardId);
    _selectedBattleTeam.removeWhere((c) => c.id == cardId);
    _teamCombatants.remove(cardId);
    if (_activeTeamIndex >= activeBattleTeam.length) {
      _activeTeamIndex = 0;
    }
    if (_lastMintedCard?.id == cardId) {
      _lastMintedCard = null;
    }
    if (!_isAuthenticated) {
      await _persistLocalGuestCards();
    }
    notifyListeners();
    _emitMessage('Dismantled card $cardId.');
  }

  Future<void> playBattleTurn(LegalEnemyAction playerAction) =>
      _resolveBattleTurn(playerAction: playerAction);

  Future<void> _resolveBattleTurn({
    required LegalEnemyAction? playerAction,
  }) async {
    if (_battleState.isGameOver) {
      _emitMessage('Battle is over! Resetting arena...');
      resetBattle();
      return;
    }
    if (playerAction != null && _battleState.player.isDefeated) {
      _emitMessage('This character is defeated. Switch to another card.');
      return;
    }

    _ensureTeamCombatants();
    final activeCardId = activeBattleCard.id;
    final activeEnemyCardId = activeEnemyCard.id;
    _isResolvingTurn = true;
    notifyListeners();

    try {
      final enemyActions = BattleCardSkillSet.forCard(activeEnemyCard)
          .where(
            (skill) =>
                skill.action.cardType != CardType.stun ||
                (_enemyStunCooldowns[activeEnemyCardId] ?? 0) == 0,
          )
          .map((skill) => skill.action)
          .toList();
      final enemyObs =
          _battleState.createObservation(legalActions: enemyActions);
      final proposedEnemyActionId = await _enemyPolicy.chooseAction(enemyObs);
      final enemyAction = validateEnemyAction(enemyObs, proposedEnemyActionId);

      final nextState = _battleEngine.resolveTurn(
        state: _battleState,
        playerAction: playerAction,
        enemyAction: enemyAction,
      );

      _teamCombatants[activeCardId] = nextState.player;
      _enemyTeamCombatants[activeEnemyCardId] = nextState.enemy;
      var nextEnemyCardId = activeEnemyCardId;
      final hasLivingPlayerTeam = activeBattleTeam.any(
        (card) => _teamCombatants[card.id]?.isDefeated != true,
      );
      final hasLivingEnemyTeam = _enemyTeamCards.any(
        (card) => _enemyTeamCombatants[card.id]?.isDefeated != true,
      );
      if (nextState.enemy.isDefeated && hasLivingEnemyTeam) {
        _activeEnemyTeamIndex = _enemyTeamCards.indexWhere(
          (card) => _enemyTeamCombatants[card.id]?.isDefeated != true,
        );
        nextEnemyCardId = _enemyTeamCards[_activeEnemyTeamIndex].id;
      }
      final nextEnemy = hasLivingEnemyTeam
          ? _enemyTeamCombatants[nextEnemyCardId]!
          : nextState.enemy;
      _battleState = nextState.copyWith(
        enemy: nextEnemy,
        hasLivingPlayerTeam: hasLivingPlayerTeam,
        hasLivingEnemyTeam: hasLivingEnemyTeam,
        playerTeamRemainingHp:
            _remainingTeamHp(activeBattleTeam, _teamCombatants),
        enemyTeamRemainingHp:
            _remainingTeamHp(_enemyTeamCards, _enemyTeamCombatants),
      );
      final enemyUsedStun =
          _battleState.history.last.enemyAction?.cardType == CardType.stun;
      _advanceEnemyStunCooldowns();
      if (enemyUsedStun) {
        _enemyStunCooldowns[activeEnemyCardId] = 2;
      }
      _lastTurnSummary = _battleState.history.isNotEmpty
          ? _battleState.history.last.summary
          : null;
      notifyListeners();

      if (_battleState.isGameOver) {
        final winnerText = _battleState.winner == CombatantSide.player
            ? 'Victory! Player defeated the enemy!'
            : _battleState.winner == CombatantSide.enemy
                ? 'Defeat! Player was defeated!'
                : 'Draw match!';
        _emitMessage(winnerText);
        await _recordCompletedBattle(_battleState);
      }
    } finally {
      _isResolvingTurn = false;
      notifyListeners();
    }
  }

  void selectActiveBattleCard(int index) {
    final team = activeBattleTeam;
    if (index < 0 || index >= team.length || index == activeBattleCardIndex) {
      return;
    }
    _ensureTeamCombatants();
    _teamCombatants[activeBattleCard.id] = _battleState.player;
    final incoming = _teamCombatants[team[index].id]!;
    if (incoming.isDefeated) return;

    _activeTeamIndex = index;
    _battleState = _battleState.copyWith(
      player: incoming,
      hasLivingPlayerTeam: _teamCombatants.values.any(
        (combatant) => !combatant.isDefeated,
      ),
    );
    notifyListeners();
  }

  Future<void> switchActiveBattleCard(int index) async {
    final team = activeBattleTeam;
    if (index < 0 ||
        index >= team.length ||
        index == activeBattleCardIndex ||
        _isResolvingTurn ||
        _battleState.isGameOver) {
      return;
    }

    _ensureTeamCombatants();
    final previousIndex = activeBattleCardIndex;
    _teamCombatants[activeBattleCard.id] = _battleState.player;
    final nextCard = team[index];
    final nextCombatant = _teamCombatants[nextCard.id]!;
    if (nextCombatant.isDefeated) {
      _emitMessage('Selected character is defeated.');
      return;
    }

    final turnBeforeSwitch = _battleState.turnNumber;
    _activeTeamIndex = index;
    _battleState = _battleState.copyWith(
      player: nextCombatant,
      hasLivingPlayerTeam: _teamCombatants.values.any(
        (combatant) => !combatant.isDefeated,
      ),
    );
    notifyListeners();

    try {
      await _resolveBattleTurn(playerAction: null);
    } finally {
      if (_battleState.turnNumber == turnBeforeSwitch) {
        _activeTeamIndex = previousIndex;
        _battleState = _battleState.copyWith(
          player: _teamCombatants[team[previousIndex].id],
        );
      } else {
        _advanceSkillCooldowns();
      }
      notifyListeners();
    }
  }

  void _advanceSkillCooldowns() {
    final updatedSpecial = <String, int>{};
    for (final entry in _specialCooldowns.entries) {
      final remaining = entry.value - 1;
      if (remaining > 0) {
        updatedSpecial[entry.key] = remaining;
      }
    }
    _specialCooldowns
      ..clear()
      ..addAll(updatedSpecial);

    final updatedBasic = <String, Map<BattleSkillSlot, int>>{};
    for (final cardEntry in _basicSkillCooldowns.entries) {
      final cardCooldowns = <BattleSkillSlot, int>{};
      for (final entry in cardEntry.value.entries) {
        final remaining = entry.value - 1;
        if (remaining > 0) {
          cardCooldowns[entry.key] = remaining;
        }
      }
      if (cardCooldowns.isNotEmpty) {
        updatedBasic[cardEntry.key] = cardCooldowns;
      }
    }
    _basicSkillCooldowns
      ..clear()
      ..addAll(updatedBasic);
  }

  int _basicSkillCooldownFor(String cardId, BattleSkillSlot slot) =>
      _basicSkillCooldowns[cardId]?[slot] ?? 0;

  Future<void> playBattleSkill(BattleCardSkill skill) async {
    final activeId = activeBattleCard.id;
    final currentCooldown = skill.isSpecial
        ? specialCooldownFor(activeId)
        : _basicSkillCooldownFor(activeId, skill.slot);
    if (currentCooldown > 0) {
      _emitMessage(
        '${skill.name} is recharging ($currentCooldown turn left).',
      );
      return;
    }

    final turnBeforeAction = _battleState.turnNumber;
    await playBattleTurn(skill.action);

    if (_battleState.turnNumber == turnBeforeAction) return;

    _advanceSkillCooldowns();

    if (!_battleState.isGameOver) {
      if (skill.isSpecial) {
        _specialCooldowns[activeId] = 2;
      } else {
        _basicSkillCooldowns.putIfAbsent(activeId, () => {})[skill.slot] = 1;
      }
    }
    notifyListeners();
  }

  void openEnemySelect() {
    _battleStage = BattleFlowStage.enemySelect;
    _pendingMission = null;
    notifyListeners();
  }

  void selectMissionForTeam(DungeonMission mission) {
    _pendingMission = mission;
    _battleStage = BattleFlowStage.teamSelect;
    notifyListeners();
  }

  void startBattleWithTeam(DungeonMission mission, List<GameCard> team) {
    final effectiveTeam = team.isEmpty ? [starterCard] : team.take(4).toList();
    _pendingMission = mission;
    _activeMission = mission;
    _selectedBattleTeam
      ..clear()
      ..addAll(effectiveTeam);
    _activeTeamIndex = 0;
    _initializeEnemyTeam(mission);
    _initializeTeamCombatants(effectiveTeam);
    _basicSkillCooldowns.clear();
    _specialCooldowns.clear();
    _battleState = _initialBattleState(enemyMaxHp: mission.enemyMaxHp).copyWith(
      hasLivingPlayerTeam: true,
      hasLivingEnemyTeam: true,
      playerTeamRemainingHp:
          effectiveTeam.length * _healthyPlayerCombatant.maxHp,
      enemyTeamRemainingHp: mission.enemyMaxHp * _enemyTeamCards.length,
    );
    _lastTurnSummary = null;
    _battleStage = BattleFlowStage.fighting;
    notifyListeners();
  }

  void startMission(DungeonMission mission) {
    _pendingMission = mission;
    _activeMission = mission;
    _activeTeamIndex = 0;
    _initializeEnemyTeam(mission);
    _initializeTeamCombatants(activeBattleTeam);
    _basicSkillCooldowns.clear();
    _specialCooldowns.clear();
    _battleState = _initialBattleState(enemyMaxHp: mission.enemyMaxHp).copyWith(
      hasLivingPlayerTeam: true,
      hasLivingEnemyTeam: true,
      playerTeamRemainingHp:
          activeBattleTeam.length * _healthyPlayerCombatant.maxHp,
      enemyTeamRemainingHp: mission.enemyMaxHp * _enemyTeamCards.length,
    );
    _lastTurnSummary = null;
    _battleStage = BattleFlowStage.fighting;
    notifyListeners();
  }

  void resetBattle() {
    _activeTeamIndex = 0;
    _initializeTeamCombatants(activeBattleTeam);
    final mission = _activeMission ?? DungeonMission.all.first;
    _initializeEnemyTeam(mission);
    _basicSkillCooldowns.clear();
    _specialCooldowns.clear();
    _battleState = _initialBattleState(enemyMaxHp: mission.enemyMaxHp).copyWith(
      hasLivingPlayerTeam: true,
      hasLivingEnemyTeam: true,
      playerTeamRemainingHp:
          activeBattleTeam.length * _healthyPlayerCombatant.maxHp,
      enemyTeamRemainingHp: mission.enemyMaxHp * _enemyTeamCards.length,
    );
    _lastTurnSummary = null;
    notifyListeners();
  }

  Future<void> signInWithGoogle() async {
    await _performSignIn(() => _authRepository.signInWithGoogle());
  }

  Future<void> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    await _performSignIn(
      () => _authRepository.signInWithEmailAndPassword(
        email: email,
        password: password,
      ),
    );
  }

  Future<void> registerWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    await _performSignIn(
      () => _authRepository.registerWithEmailAndPassword(
        email: email,
        password: password,
      ),
    );
  }

  Future<void> _performSignIn(Future<AuthUser> Function() signInAction) async {
    _isAuthBusy = true;
    _authErrorMessage = null;
    notifyListeners();
    try {
      final user = await signInAction();
      UserProfile? existingProfile;
      try {
        existingProfile = await _profileRepository.getProfile(userId: user.id);
        if (existingProfile == null) {
          await _profileRepository.saveProfile(
            userId: user.id,
            profile: UserProfile(
              id: user.id,
              email: user.email,
              displayName: user.displayName,
              isAnonymous: user.isAnonymous,
              notificationsEnabled: false,
            ),
          );
        }
      } on ProfileRepositoryException catch (e) {
        _emitMessage('Profile load warning: ${e.message}');
      }

      final wasAuthenticated = _isAuthenticated;
      final guestCardsToMigrate = (!wasAuthenticated && _localCardStore != null)
          ? _collection.where((c) => c.id != starterCard.id).toList()
          : const <GameCard>[];

      _isAuthenticated = true;
      _userId = user.id;
      _userEmail = user.email;
      _displayName = existingProfile?.displayName ?? user.displayName;
      _notificationsEnabled = existingProfile?.notificationsEnabled ?? false;

      if (_preferences.rememberMe &&
          user.email != null &&
          user.email!.isNotEmpty) {
        _preferences = _preferences.copyWith(rememberedEmail: user.email);
        await _preferencesStore.save(_preferences);
      }

      if (_notificationsEnabled) {
        try {
          final status = await _notificationService.requestPermission();
          if (status == NotificationPermissionStatus.granted) {
            await _notificationService.subscribeToTopic('dungeon_alerts');
          } else {
            _notificationsEnabled = false;
          }
        } catch (_) {
          _notificationsEnabled = false;
        }
      }

      await reloadCollection();
      if (guestCardsToMigrate.isNotEmpty) {
        var migratedCount = 0;
        final uploadedGuestCardIds = <String>{};
        final existingIds = _collection.map((c) => c.id).toSet();
        for (final guestCard in guestCardsToMigrate.reversed) {
          do {
            _mintCounter += 1;
          } while (existingIds.contains('card-$_mintCounter'));
          final migratedId = 'card-$_mintCounter';
          existingIds.add(migratedId);
          final migrated = GameCard(
            id: migratedId,
            ownerId: user.id,
            type: guestCard.type,
            rarity: guestCard.rarity,
            stats: guestCard.stats,
            generationVersion: guestCard.generationVersion,
          );
          try {
            await _cardRepository.saveCard(userId: user.id, card: migrated);
            _collection.insert(0, migrated);
            migratedCount += 1;
            uploadedGuestCardIds.add(guestCard.id);
          } on CardRepositoryException catch (e) {
            _emitMessage('Sync warning for $migratedId: ${e.message}');
          }
        }
        final localCardStore = _localCardStore;
        if (localCardStore != null && uploadedGuestCardIds.isNotEmpty) {
          final localCards = await localCardStore.loadCards();
          await localCardStore.saveCards(
            localCards
                .where((card) => !uploadedGuestCardIds.contains(card.id))
                .toList(),
          );
        }
        if (migratedCount > 0) {
          _emitMessage('Synced $migratedCount local card(s) to your account!');
          notifyListeners();
        }
      }
      await reloadBattleHistory();
    } catch (e) {
      final cleaned = e.toString().replaceFirst(RegExp(r'^\[.*?\]\s*'), '');
      _authErrorMessage = cleaned;
      _emitMessage('Authentication failed: $cleaned');
    } finally {
      _isAuthBusy = false;
      notifyListeners();
    }
  }

  Future<void> _persistLocalGuestCards() async {
    final store = _localCardStore;
    if (store == null || _isAuthenticated) return;
    final guestCards =
        _collection.where((c) => c.id != starterCard.id).toList();
    await store.saveCards(guestCards);
  }

  Future<void> initializeSession() async {
    _preferences = await _preferencesStore.load();
    final existingUser = _authRepository.currentUser;
    if (existingUser != null) {
      if (_preferences.rememberMe) {
        await _performSignIn(() async => existingUser);
        return;
      } else {
        await _authRepository.signOut();
      }
    }
    if (_localCardStore != null) {
      final savedGuestCards = await _localCardStore.loadCards();
      if (savedGuestCards.isNotEmpty) {
        _collection
          ..clear()
          ..addAll(savedGuestCards)
          ..add(starterCard);
        for (final card in savedGuestCards) {
          final match = RegExp(r'^card-(\d+)$').firstMatch(card.id);
          if (match != null) {
            final parsed = int.tryParse(match.group(1)!);
            if (parsed != null && parsed > _mintCounter) {
              _mintCounter = parsed;
            }
          }
        }
      }
    }
    notifyListeners();
  }

  Future<void> setRememberMe(bool value) async {
    _preferences = _preferences.copyWith(
      rememberMe: value,
      clearRememberedEmail: !value,
    );
    await _preferencesStore.save(_preferences);
    notifyListeners();
  }

  Future<void> setSkipOpeningSequence(bool value) async {
    _preferences = _preferences.copyWith(skipOpeningSequence: value);
    await _preferencesStore.save(_preferences);
    notifyListeners();
  }

  Future<void> sendPasswordResetEmail(String email) async {
    _isAuthBusy = true;
    _authErrorMessage = null;
    notifyListeners();
    try {
      await _authRepository.sendPasswordResetEmail(email: email);
      _emitMessage('Password reset email sent to ${email.trim()}.');
    } catch (e) {
      final cleaned = e.toString().replaceFirst(RegExp(r'^\[.*?\]\s*'), '');
      _authErrorMessage = cleaned;
      _emitMessage('Password reset failed: $cleaned');
    } finally {
      _isAuthBusy = false;
      notifyListeners();
    }
  }

  Future<void> updateDisplayName(String newName) async {
    if (!_isAuthenticated || _userId == null) return;
    _isAuthBusy = true;
    notifyListeners();
    try {
      final updated = await _authRepository.updateDisplayName(newName);
      _displayName = updated.displayName;
      final existingProfile =
          await _profileRepository.getProfile(userId: _userId!);
      if (existingProfile != null) {
        await _profileRepository.saveProfile(
          userId: _userId!,
          profile: existingProfile.copyWith(displayName: _displayName),
        );
      }
      _emitMessage('Alchemist name updated to ${_displayName ?? newName}.');
    } catch (e) {
      final cleaned = e.toString().replaceFirst(RegExp(r'^\[.*?\]\s*'), '');
      _emitMessage('Name update failed: $cleaned');
    } finally {
      _isAuthBusy = false;
      notifyListeners();
    }
  }

  Future<void> clearLocalData() async {
    _localCellCaptureCounts = {};
    _lastRarityEvaluation = null;
    _lastPhotoSource = null;
    _lastMintedCard = null;
    _clearedMissionIds.clear();
    _preferences = _preferences.copyWith(clearRememberedEmail: true);
    await _preferencesStore.save(_preferences);
    if (_localCardStore != null) {
      await _localCardStore.clear();
      if (!_isAuthenticated) {
        _collection
          ..clear()
          ..add(starterCard);
        _selectedBattleTeam.clear();
        _activeTeamIndex = 0;
        _specialCooldowns.clear();
        _basicSkillCooldowns.clear();
        _enemyStunCooldowns.clear();
        _battleStage = BattleFlowStage.enemySelect;
      }
    }
    notifyListeners();
    _emitMessage('Local exploration cache cleared.');
  }

  Future<void> deleteAccountAndData() async {
    final uid = _userId;
    if (!_isAuthenticated || uid == null) return;
    _isAuthBusy = true;
    _authErrorMessage = null;
    notifyListeners();
    try {
      final persistedCards = await _cardRepository.getCards(userId: uid);
      for (final card in persistedCards) {
        await _cardRepository.deleteCard(userId: uid, cardId: card.id);
      }
      final persistedBattles =
          await _battleHistoryRepository.getBattles(userId: uid);
      for (final record in persistedBattles) {
        await _battleHistoryRepository.deleteBattle(
          userId: uid,
          battleId: record.id,
        );
      }
      await _profileRepository.deleteProfile(userId: uid);
      try {
        await _notificationService.unsubscribeFromTopic('dungeon_alerts');
      } catch (_) {}
      await _authRepository.deleteAccount();

      _isAuthenticated = false;
      _userId = null;
      _userEmail = null;
      _displayName = null;
      _notificationsEnabled = false;
      _localCellCaptureCounts = {};
      _lastRarityEvaluation = null;
      _lastPhotoSource = null;
      _lastMintedCard = null;
      _activeMission = null;
      _pendingMission = null;
      _selectedBattleTeam.clear();
      _activeTeamIndex = 0;
      _specialCooldowns.clear();
      _basicSkillCooldowns.clear();
      _enemyStunCooldowns.clear();
      _battleStage = BattleFlowStage.enemySelect;
      _clearedMissionIds.clear();
      _collectionErrorMessage = null;
      _collection
        ..clear()
        ..add(starterCard);
      _battleHistory.clear();
      _preferences = _preferences.copyWith(clearRememberedEmail: true);
      await _preferencesStore.save(_preferences);
      _emitMessage('Account and all cloud data permanently deleted.');
    } catch (e) {
      final cleaned = e.toString().replaceFirst(RegExp(r'^\[.*?\]\s*'), '');
      _authErrorMessage = cleaned;
      _emitMessage('Account deletion failed: $cleaned');
    } finally {
      _isAuthBusy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _authRepository.signOut();
    _isAuthenticated = false;
    _authErrorMessage = null;
    _userId = null;
    _userEmail = null;
    _displayName = null;
    _notificationsEnabled = false;
    _localCellCaptureCounts = {};
    _lastRarityEvaluation = null;
    _lastPhotoSource = null;
    _lastMintedCard = null;
    _activeMission = null;
    _pendingMission = null;
    _selectedBattleTeam.clear();
    _activeTeamIndex = 0;
    _specialCooldowns.clear();
    _basicSkillCooldowns.clear();
    _enemyStunCooldowns.clear();
    _battleStage = BattleFlowStage.enemySelect;
    _clearedMissionIds.clear();
    _collectionErrorMessage = null;
    _collection
      ..clear()
      ..add(starterCard);
    _battleHistory.clear();
    notifyListeners();
  }

  Future<void> reloadBattleHistory() async {
    if (!_isAuthenticated || _userId == null) {
      _battleHistory.clear();
      notifyListeners();
      return;
    }
    try {
      final persisted =
          await _battleHistoryRepository.getBattles(userId: _userId!);
      _battleHistory
        ..clear()
        ..addAll(persisted);
      for (final record in persisted) {
        final match = RegExp(r'^battle-(\d+)$').firstMatch(record.id);
        if (match != null) {
          final parsed = int.tryParse(match.group(1)!);
          if (parsed != null && parsed > _battleCounter) {
            _battleCounter = parsed;
          }
        }
      }
      notifyListeners();
    } on BattleHistoryRepositoryException catch (e) {
      _emitMessage('Battle history sync warning: ${e.message}');
    }
  }

  Future<void> _recordCompletedBattle(BattleState completedState) async {
    final outcome = completedState.winner == CombatantSide.player
        ? BattleOutcome.victory
        : completedState.winner == CombatantSide.enemy
            ? BattleOutcome.defeat
            : BattleOutcome.draw;
    final existingIds = _battleHistory.map((b) => b.id).toSet();
    do {
      _battleCounter += 1;
    } while (existingIds.contains('battle-$_battleCounter'));
    final battleId = 'battle-$_battleCounter';
    final record = BattleHistoryRecord(
      id: battleId,
      userId: _isAuthenticated ? (_userId ?? 'player') : 'guest',
      outcome: outcome,
      turnsPlayed: (completedState.turnNumber - 1).clamp(1, 51),
      playerFinalHp: completedState.player.hp,
      enemyFinalHp: completedState.enemy.hp,
    );

    if (_isAuthenticated && _userId != null) {
      try {
        await _battleHistoryRepository.recordBattle(
          userId: _userId!,
          record: record,
        );
      } on BattleHistoryRepositoryException catch (e) {
        _emitMessage('Failed to save battle history: ${e.message}');
      }
    }

    _battleHistory.insert(0, record);
    if (outcome == BattleOutcome.victory && _activeMission != null) {
      _clearedMissionIds.add(_activeMission!.id);
    }
    notifyListeners();

    if (_notificationsEnabled && outcome == BattleOutcome.victory) {
      await _triggerOptInNotification(
        title: 'Dungeon Victory Recorded!',
        body:
            'Encounter $battleId cleared with ${completedState.player.hp} HP remaining ($victoriesCount total wins).',
      );
    }
  }

  Future<void> _triggerOptInNotification({
    required String title,
    required String body,
  }) async {
    try {
      await _notificationService.sendDemoNotification(
        title: title,
        body: body,
      );
    } catch (_) {
      // Non-fatal if permission is not granted.
    }
  }

  Future<void> toggleNotifications(bool enabled) async {
    if (!_isAuthenticated || _userId == null) return;

    if (enabled) {
      final osGranted =
          await _permissionService.requestNotificationPermission();
      if (!osGranted) {
        _emitMessage('Notification permission denied.');
        return;
      }
      final status = await _notificationService.requestPermission();
      if (status != NotificationPermissionStatus.granted) {
        _emitMessage('Notification permission denied.');
        return;
      }
      await _notificationService.subscribeToTopic('dungeon_alerts');
    } else {
      await _notificationService.unsubscribeFromTopic('dungeon_alerts');
    }

    try {
      final profile = await _profileRepository.getProfile(userId: _userId!);
      if (profile != null) {
        await _profileRepository.saveProfile(
          userId: _userId!,
          profile: profile.copyWith(notificationsEnabled: enabled),
        );
      }
      _notificationsEnabled = enabled;
      notifyListeners();
    } on ProfileRepositoryException catch (e) {
      _emitMessage('Failed to update notification preference: ${e.message}');
    }
  }

  Future<void> sendDemoNotification() async {
    try {
      await _notificationService.sendDemoNotification(
        title: 'Rift Detected Nearby',
        body: 'Explore a new location cell to transmute rare cards!',
      );
    } on StateError catch (e) {
      _emitMessage(e.message);
    }
  }

  void _emitMessage(String message) {
    if (!_messageController.isClosed) {
      _messageController.add(message);
    }
  }

  @override
  void dispose() {
    _notificationSub?.cancel();
    _messageController.close();
    super.dispose();
  }
}
