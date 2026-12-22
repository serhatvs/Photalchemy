import 'dart:math' as math;
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';

enum CombatantSide { player, enemy, draw }

/// State of a combatant (player or enemy AI).
class BattleCombatant {
  const BattleCombatant({
    required this.hp,
    required this.maxHp,
    required this.shield,
    required this.isStunned,
  })  : assert(hp >= 0, 'HP must be nonnegative'),
        assert(maxHp > 0, 'Max HP must be positive'),
        assert(shield >= 0, 'Shield must be nonnegative');

  final int hp;
  final int maxHp;
  final int shield;
  final bool isStunned;

  bool get isDefeated => hp <= 0;

  BattleCombatant copyWith({
    int? hp,
    int? maxHp,
    int? shield,
    bool? isStunned,
  }) {
    return BattleCombatant(
      hp: hp ?? this.hp,
      maxHp: maxHp ?? this.maxHp,
      shield: shield ?? this.shield,
      isStunned: isStunned ?? this.isStunned,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BattleCombatant &&
          runtimeType == other.runtimeType &&
          hp == other.hp &&
          maxHp == other.maxHp &&
          shield == other.shield &&
          isStunned == other.isStunned;

  @override
  int get hashCode => Object.hash(hp, maxHp, shield, isStunned);

  @override
  String toString() =>
      'Combatant(HP: $hp/$maxHp, Shield: $shield, Stunned: $isStunned)';
}

/// Recorded outcome of a single turn resolution.
class TurnResult {
  const TurnResult({
    required this.turnNumber,
    required this.playerAction,
    required this.enemyAction,
    required this.damageToPlayer,
    required this.damageToEnemy,
    required this.playerShieldAbsorbed,
    required this.enemyShieldAbsorbed,
    required this.playerStunned,
    required this.enemyStunned,
    required this.summary,
  });

  final int turnNumber;
  final LegalEnemyAction? playerAction;
  final LegalEnemyAction? enemyAction;
  final int damageToPlayer;
  final int damageToEnemy;
  final int playerShieldAbsorbed;
  final int enemyShieldAbsorbed;
  final bool playerStunned;
  final bool enemyStunned;
  final String summary;

  @override
  String toString() => 'Turn $turnNumber: $summary';
}

/// Full game state of an active or concluded battle.
class BattleState {
  BattleState({
    required this.turnNumber,
    required this.player,
    required this.enemy,
    this.lastPlayerCardType,
    this.hasLivingPlayerTeam,
    this.hasLivingEnemyTeam,
    this.playerTeamRemainingHp,
    this.enemyTeamRemainingHp,
    List<TurnResult>? history,
  }) : history = List.unmodifiable(history ?? const []);

  final int turnNumber;
  final BattleCombatant player;
  final BattleCombatant enemy;
  final CardType? lastPlayerCardType;
  final bool? hasLivingPlayerTeam;
  final bool? hasLivingEnemyTeam;
  final int? playerTeamRemainingHp;
  final int? enemyTeamRemainingHp;
  final List<TurnResult> history;

  bool get isPlayerDefeated =>
      hasLivingPlayerTeam == null ? player.isDefeated : !hasLivingPlayerTeam!;

  bool get isEnemyDefeated =>
      hasLivingEnemyTeam == null ? enemy.isDefeated : !hasLivingEnemyTeam!;

  bool get isGameOver =>
      isPlayerDefeated || isEnemyDefeated || turnNumber > maxAllowedTurns;

  static const int maxAllowedTurns = 50;

  CombatantSide? get winner {
    if (!isGameOver) return null;
    if (isPlayerDefeated && isEnemyDefeated) return CombatantSide.draw;
    if (isPlayerDefeated) return CombatantSide.enemy;
    if (isEnemyDefeated) return CombatantSide.player;
    // Tie-break turn limit reached: highest remaining team HP wins
    final playerHp = playerTeamRemainingHp ?? player.hp;
    final enemyHp = enemyTeamRemainingHp ?? enemy.hp;
    if (playerHp > enemyHp) return CombatantSide.player;
    if (enemyHp > playerHp) return CombatantSide.enemy;
    return CombatantSide.draw;
  }

  BattleState copyWith({
    BattleCombatant? player,
    BattleCombatant? enemy,
    bool? hasLivingPlayerTeam,
    bool? hasLivingEnemyTeam,
    int? playerTeamRemainingHp,
    int? enemyTeamRemainingHp,
  }) {
    return BattleState(
      turnNumber: turnNumber,
      player: player ?? this.player,
      enemy: enemy ?? this.enemy,
      lastPlayerCardType: lastPlayerCardType,
      hasLivingPlayerTeam: hasLivingPlayerTeam ?? this.hasLivingPlayerTeam,
      hasLivingEnemyTeam: hasLivingEnemyTeam ?? this.hasLivingEnemyTeam,
      playerTeamRemainingHp:
          playerTeamRemainingHp ?? this.playerTeamRemainingHp,
      enemyTeamRemainingHp: enemyTeamRemainingHp ?? this.enemyTeamRemainingHp,
      history: history,
    );
  }

  /// Exports an immutable snapshot that an enemy AI policy may observe legally.
  EnemyObservation createObservation({
    required List<LegalEnemyAction> legalActions,
  }) {
    return EnemyObservation(
      enemyHp: enemy.hp,
      playerHp: player.hp,
      enemyShield: enemy.shield,
      playerShield: player.shield,
      turnNumber: turnNumber,
      playerStunned: player.isStunned,
      enemyStunned: enemy.isStunned,
      lastObservedPlayerCard: lastPlayerCardType,
      legalActions: legalActions,
    );
  }
}

/// Deterministic combat rules engine.
///
/// Implements simultaneous card resolution, defense shielding, damage calculations,
/// stun application and infinite-reflect prevention according to QUALITY.md.
class BattleEngine {
  const BattleEngine();

  /// Resolves one turn between player and enemy actions deterministically.
  BattleState resolveTurn({
    required BattleState state,
    LegalEnemyAction? playerAction,
    LegalEnemyAction? enemyAction,
  }) {
    if (state.isGameOver) {
      throw StateError('Cannot resolve turn on an already finished battle');
    }

    var playerHp = state.player.hp;
    var playerShield = state.player.shield;
    var enemyHp = state.enemy.hp;
    var enemyShield = state.enemy.shield;

    // Effective actions: stunned combatants cannot act
    final effectivePlayerAction = state.player.isStunned ? null : playerAction;
    final effectiveEnemyAction = state.enemy.isStunned ? null : enemyAction;

    // 1. Process Defense actions first (adds shields before attacks land)
    if (effectivePlayerAction?.cardType == CardType.defense) {
      playerShield += effectivePlayerAction!.strength;
    }
    if (effectiveEnemyAction?.cardType == CardType.defense) {
      enemyShield += effectiveEnemyAction!.strength;
    }

    // 2. Calculate raw incoming attacks
    var rawDamageToEnemy = 0;
    var rawDamageToPlayer = 0;

    if (effectivePlayerAction?.cardType == CardType.attack) {
      rawDamageToEnemy += effectivePlayerAction!.strength;
    }
    if (effectiveEnemyAction?.cardType == CardType.attack) {
      rawDamageToPlayer += effectiveEnemyAction!.strength;
    }

    // 3. Process Reflect actions
    // Edge case from TESTING.md: prevent infinite reflect loops if both play reflect
    final playerReflects = effectivePlayerAction?.cardType == CardType.reflect;
    final enemyReflects = effectiveEnemyAction?.cardType == CardType.reflect;

    if (playerReflects && enemyReflects) {
      // Both reflect: reflections cancel each other out safely; no looping.
      rawDamageToPlayer = 0;
      rawDamageToEnemy = 0;
    } else {
      if (playerReflects && rawDamageToPlayer > 0) {
        // Player reflects incoming attack back to enemy
        rawDamageToEnemy += rawDamageToPlayer;
        rawDamageToPlayer = 0;
      }
      if (enemyReflects && rawDamageToEnemy > 0) {
        // Enemy reflects incoming attack back to player
        rawDamageToPlayer += rawDamageToEnemy;
        rawDamageToEnemy = 0;
      }
    }

    // 4. Apply damage through shields to HP (ensuring non-negative HP)
    final playerShieldAbsorbed = math.min(playerShield, rawDamageToPlayer);
    playerShield -= playerShieldAbsorbed;
    final finalDamageToPlayer = rawDamageToPlayer - playerShieldAbsorbed;
    playerHp = math.max(0, playerHp - finalDamageToPlayer);

    final enemyShieldAbsorbed = math.min(enemyShield, rawDamageToEnemy);
    enemyShield -= enemyShieldAbsorbed;
    final finalDamageToEnemy = rawDamageToEnemy - enemyShieldAbsorbed;
    enemyHp = math.max(0, enemyHp - finalDamageToEnemy);

    // 5. Determine Stun for NEXT turn. A target already stunned this turn
    // cannot have the effect refreshed before it expires.
    final nextEnemyStunned = effectivePlayerAction?.cardType == CardType.stun &&
        enemyHp > 0 &&
        !state.enemy.isStunned;
    final nextPlayerStunned = effectiveEnemyAction?.cardType == CardType.stun &&
        playerHp > 0 &&
        !state.player.isStunned;

    // 6. Record turn history and summary
    final summary = 'Turn ${state.turnNumber}: '
        'Player did ${effectivePlayerAction?.id ?? "Pass"} (took $finalDamageToPlayer dmg), '
        'Enemy did ${effectiveEnemyAction?.id ?? "Pass"} (took $finalDamageToEnemy dmg)';

    final turnResult = TurnResult(
      turnNumber: state.turnNumber,
      playerAction: effectivePlayerAction,
      enemyAction: effectiveEnemyAction,
      damageToPlayer: finalDamageToPlayer,
      damageToEnemy: finalDamageToEnemy,
      playerShieldAbsorbed: playerShieldAbsorbed,
      enemyShieldAbsorbed: enemyShieldAbsorbed,
      playerStunned: nextPlayerStunned,
      enemyStunned: nextEnemyStunned,
      summary: summary,
    );

    return BattleState(
      turnNumber: state.turnNumber + 1,
      player: state.player.copyWith(
        hp: playerHp,
        shield: playerShield,
        isStunned: nextPlayerStunned,
      ),
      enemy: state.enemy.copyWith(
        hp: enemyHp,
        shield: enemyShield,
        isStunned: nextEnemyStunned,
      ),
      lastPlayerCardType: effectivePlayerAction?.cardType,
      hasLivingPlayerTeam: state.hasLivingPlayerTeam,
      hasLivingEnemyTeam: state.hasLivingEnemyTeam,
      playerTeamRemainingHp: state.playerTeamRemainingHp,
      enemyTeamRemainingHp: state.enemyTeamRemainingHp,
      history: [...state.history, turnResult],
    );
  }

  /// Deterministically simulates a match between two AI policies up to conclusion.
  Future<BattleState> simulateMatch({
    required BattleState initialState,
    required EnemyPolicy playerPolicy,
    required EnemyPolicy enemyPolicy,
    required List<LegalEnemyAction> playerDeck,
    required List<LegalEnemyAction> enemyDeck,
  }) async {
    var state = initialState;

    while (!state.isGameOver) {
      final playerObs = BattleState(
        turnNumber: state.turnNumber,
        player: state.enemy,
        enemy: state.player,
        lastPlayerCardType: state.history.isNotEmpty
            ? state.history.last.enemyAction?.cardType
            : null,
      ).createObservation(legalActions: playerDeck);
      final enemyObs = state.createObservation(legalActions: enemyDeck);

      final playerId = state.player.isStunned
          ? null
          : await playerPolicy.chooseAction(playerObs);
      final enemyId = state.enemy.isStunned
          ? null
          : await enemyPolicy.chooseAction(enemyObs);

      final pAction =
          playerId != null ? validateEnemyAction(playerObs, playerId) : null;
      final eAction =
          enemyId != null ? validateEnemyAction(enemyObs, enemyId) : null;

      state = resolveTurn(
        state: state,
        playerAction: pAction,
        enemyAction: eAction,
      );
    }

    return state;
  }
}
