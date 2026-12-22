import 'dart:async';
import 'package:flutter/material.dart';
import 'package:photalchemy/app/app_controller.dart';
import 'package:photalchemy/core/notifications/notification_service.dart';
import 'package:photalchemy/features/auth/domain/auth_repository.dart';
import 'package:photalchemy/features/auth/domain/profile_repository.dart';
import 'package:photalchemy/features/auth/presentation/account_page.dart';
import 'package:photalchemy/features/battle/domain/battle_engine.dart';
import 'package:photalchemy/features/battle/domain/dungeon_mission.dart';
import 'package:photalchemy/features/battle/presentation/battle_page.dart';
import 'package:photalchemy/features/battle/presentation/mission_select_page.dart';
import 'package:photalchemy/features/battle/presentation/team_select_page.dart';
import 'package:photalchemy/features/cards/domain/card_repository.dart';
import 'package:photalchemy/features/collection/presentation/collection_page.dart';
import 'package:photalchemy/features/exploration/domain/rarity_policy.dart';
import 'package:photalchemy/features/exploration/presentation/explore_page.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.controller,
    this.authRepository,
    this.cardRepository,
    this.profileRepository,
    this.notificationService,
    this.onReturnToMenu,
    this.onOpenMissions,
  });

  final AppController? controller;
  final AuthRepository? authRepository;
  final CardRepository? cardRepository;
  final ProfileRepository? profileRepository;
  final NotificationService? notificationService;
  final VoidCallback? onReturnToMenu;
  final VoidCallback? onOpenMissions;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final AppController _controller;
  late final bool _ownsController;
  StreamSubscription<String>? _messageSub;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        AppController(
          authRepository: widget.authRepository,
          cardRepository: widget.cardRepository,
          profileRepository: widget.profileRepository,
          notificationService: widget.notificationService,
        );

    _messageSub = _controller.messages.listen((message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
    });
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final battle = _controller.battleState;
        return Scaffold(
          backgroundColor: PhotalchemyPixelColors.bgDark,
          appBar: AppBar(
            backgroundColor: PhotalchemyPixelColors.bgPanel,
            leading: widget.onReturnToMenu == null
                ? null
                : IconButton(
                    key: const Key('return_to_menu_button'),
                    icon: const Icon(Icons.home_outlined),
                    tooltip: 'Main Menu',
                    onPressed: widget.onReturnToMenu,
                  ),
            title: const Text(
              'Photalchemy',
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w900,
                letterSpacing: 1.4,
                color: PhotalchemyPixelColors.goldBright,
              ),
            ),
            actions: [
              if (_controller.selectedIndex == 2 &&
                  _controller.battleStage != BattleFlowStage.enemySelect)
                IconButton(
                  key: const Key('open_missions_button'),
                  icon: const Icon(Icons.flag_outlined),
                  tooltip: 'Change Enemy',
                  onPressed: _controller.openEnemySelect,
                ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1.5),
              child: Container(
                height: 1.5,
                color: PhotalchemyPixelColors.bgFrameBorder,
              ),
            ),
          ),
          body: SafeArea(
            child: IndexedStack(
              index: _controller.selectedIndex,
              children: [
                ExplorePage(
                  hasPermission: _controller.hasCameraPermission,
                  onRequestPermission: _controller.requestCameraPermission,
                  onCapture: _controller.captureAndTransmute,
                  onPickGallery: _controller.pickFromGalleryAndTransmute,
                  locationPermission: _controller.locationPermission,
                  currentCellName: _controller.currentCellName,
                  currentCellKey: _controller.currentLocation?.cellKey,
                  currentCellCaptures: _controller.currentCellCaptures,
                  repeatDecayThreshold: _controller.repeatDecayThreshold,
                  availableCells: _controller.availableCells,
                  onSelectCell: _controller.selectExplorationCell,
                  onToggleLocationOptOut: _controller.toggleLocationOptOut,
                  lastRarityEvaluation: _controller.lastRarityEvaluation,
                  lastPhotoSource: _controller.lastPhotoSource,
                  lastMintedCard: _controller.lastMintedCard,
                  brewSequenceId: _controller.brewSequenceId,
                  isCapturingPhoto: _controller.isCapturingPhoto,
                ),
                CollectionPage(
                  cards: _controller.collection,
                  isLoading: _controller.isCollectionLoading,
                  errorMessage: _controller.collectionErrorMessage,
                  onRetry: _controller.reloadCollection,
                  onDeleteCard: _controller.deleteCardFromCollection,
                ),
                _buildBattleStageWidget(battle),
                AccountPage(
                  isAuthenticated: _controller.isAuthenticated,
                  isAuthBusy: _controller.isAuthBusy,
                  authErrorMessage: _controller.authErrorMessage,
                  userId: _controller.userId,
                  email: _controller.userEmail,
                  displayName: _controller.displayName,
                  notificationsEnabled: _controller.notificationsEnabled,
                  victoriesCount: _controller.victoriesCount,
                  defeatsCount: _controller.defeatsCount,
                  totalEncounters: _controller.battleHistory.length,
                  cardsCount: _controller.collection.length,
                  clearedMissionsCount: _controller.clearedMissionIds.length,
                  totalMissionsCount: DungeonMission.all.length,
                  rememberMe: _controller.rememberMe,
                  rememberedEmail: _controller.rememberedEmail,
                  locationEnabled: _controller.locationPermission ==
                      LocationPermission.granted,
                  skipOpeningSequence: _controller.skipOpeningSequence,
                  onSignIn: _controller.signInWithGoogle,
                  onSignInWithEmail: (email, password) =>
                      _controller.signInWithEmailAndPassword(
                    email: email,
                    password: password,
                  ),
                  onRegisterWithEmail: (email, password) =>
                      _controller.registerWithEmailAndPassword(
                    email: email,
                    password: password,
                  ),
                  onResetPassword: _controller.sendPasswordResetEmail,
                  onToggleRememberMe: _controller.setRememberMe,
                  onUpdateDisplayName: _controller.updateDisplayName,
                  onToggleLocation: (enabled) =>
                      _controller.toggleLocationOptOut(!enabled),
                  onToggleSkipOpening: _controller.setSkipOpeningSequence,
                  onClearLocalData: _controller.clearLocalData,
                  onDeleteAccount: _controller.deleteAccountAndData,
                  onSignOut: _controller.signOut,
                  onToggleNotifications: _controller.toggleNotifications,
                  onSendDemoNotification: _controller.sendDemoNotification,
                ),
              ],
            ),
          ),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: PhotalchemyPixelColors.bgFrameBorder,
                  width: 1.5,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: _controller.selectedIndex,
              onDestinationSelected: _controller.selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore),
                  label: 'Explore',
                ),
                NavigationDestination(
                  icon: Icon(Icons.style_outlined),
                  selectedIcon: Icon(Icons.style),
                  label: 'Cards',
                ),
                NavigationDestination(
                  icon: Icon(Icons.shield_outlined),
                  selectedIcon: Icon(Icons.shield),
                  label: 'Battle',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Account',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBattleStageWidget(BattleState battle) {
    switch (_controller.battleStage) {
      case BattleFlowStage.enemySelect:
        return MissionSelectPage(
          embedded: true,
          clearedMissionIds: _controller.clearedMissionIds,
          onSelectMission: _controller.selectMissionForTeam,
          onBack: widget.onReturnToMenu,
        );
      case BattleFlowStage.teamSelect:
        final mission = _controller.pendingMission ?? DungeonMission.all.first;
        return TeamSelectPage(
          embedded: true,
          mission: mission,
          availableCards: _controller.collection,
          initialTeam: _controller.selectedBattleTeam,
          onBack: _controller.openEnemySelect,
          onStartBattle: (team) =>
              _controller.startBattleWithTeam(mission, team),
        );
      case BattleFlowStage.fighting:
        return BattlePage(
          enemyName: _controller.activeEnemyName,
          enemyCardType: _controller.activeEnemyCardType,
          enemyRarity: _controller.activeEnemyRarity,
          playerActionRarities: _controller.playerActionRarities,
          actionRaritiesById: _controller.playerActionRaritiesById,
          enemyTeamCards: _controller.enemyTeamCards,
          enemyTeamCombatants: _controller.enemyTeamCombatants,
          activeEnemyCardIndex: _controller.activeEnemyCardIndex,
          teamCards: _controller.activeBattleTeam,
          teamCombatants: _controller.battleTeamCombatants,
          activeCardIndex: _controller.activeBattleCardIndex,
          activeCardSkills: _controller.activeCardSkills,
          attackCooldown: _controller.activeCardAttackCooldown,
          defendCooldown: _controller.activeCardDefendCooldown,
          specialCooldown: _controller.activeCardSpecialCooldown,
          onSelectTeamCard: _controller.switchActiveBattleCard,
          onSkillSelected: _controller.playBattleSkill,
          enemyHp: battle.enemy.hp,
          maxEnemyHp: battle.enemy.maxHp,
          enemyShield: battle.enemy.shield,
          isEnemyStunned: battle.enemy.isStunned,
          playerHp: battle.player.hp,
          maxPlayerHp: battle.player.maxHp,
          playerShield: battle.player.shield,
          isPlayerStunned: battle.player.isStunned,
          isActiveCardDefeated: _controller.activeBattleCombatant.isDefeated,
          turnNumber: battle.turnNumber,
          isResolvingTurn: _controller.isResolvingTurn,
          isGameOver: battle.isGameOver,
          winner: battle.winner,
          lastTurnSummary: _controller.lastTurnSummary,
          legalActions: _controller.playerActions,
          onActionSelected: _controller.playBattleTurn,
          onResetBattle: _controller.resetBattle,
          onChangeMission: _controller.openEnemySelect,
        );
    }
  }
}
