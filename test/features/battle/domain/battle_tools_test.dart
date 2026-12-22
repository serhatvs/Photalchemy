import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/features/battle/domain/battle_tools.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';

void main() {
  EnemyObservation buildObservation({
    int enemyHp = 8,
    int playerHp = 6,
    int enemyShield = 1,
    int playerShield = 2,
  }) {
    return EnemyObservation(
      enemyHp: enemyHp,
      playerHp: playerHp,
      enemyShield: enemyShield,
      playerShield: playerShield,
      turnNumber: 3,
      playerStunned: false,
      enemyStunned: false,
      lastObservedPlayerCard: CardType.attack,
      legalActions: [
        LegalEnemyAction(
          id: 'strike-8',
          cardType: CardType.attack,
          strength: 8,
          effectDescription: 'Deal 8 attack damage',
        ),
        LegalEnemyAction(
          id: 'guard-4',
          cardType: CardType.defense,
          strength: 4,
          effectDescription: 'Gain 4 shield',
        ),
        LegalEnemyAction(
          id: 'stun-2',
          cardType: CardType.stun,
          strength: 2,
          effectDescription: 'Stun opponent for 1 turn',
        ),
      ],
    );
  }

  group('GuardedBattleToolExecutor', () {
    test('exposes sanitized state and legal actions without mutation', () {
      final obs = buildObservation();
      final executor = GuardedBattleToolExecutor(observation: obs);

      final stateResult = executor.execute(
        const BattleToolCall(
            name: GuardedBattleToolExecutor.getBattleStateTool),
      );
      expect(stateResult.ok, isTrue);
      expect(stateResult.payload['turnNumber'], 3);
      expect(stateResult.payload['enemyHp'], 8);
      expect(stateResult.payload['effectivePlayerHp'], 8);
      expect(stateResult.payload['lastObservedPlayerCard'], 'attack');
      expect(stateResult.payload.containsKey('location'), isFalse);

      final actionsResult = executor.execute(
        const BattleToolCall(
          name: GuardedBattleToolExecutor.getLegalActionsTool,
        ),
      );
      expect(actionsResult.ok, isTrue);
      final actions = actionsResult.payload['actions'] as List<dynamic>;
      expect(actions, hasLength(3));
      expect((actions.first as Map<String, dynamic>)['id'], 'strike-8');
    });

    test(
        'simulate_move_preview computes lethal and defensive previews accurately',
        () {
      final obs = buildObservation(
        enemyHp: 8,
        playerHp: 6,
        enemyShield: 1,
        playerShield: 2,
      );
      final executor = GuardedBattleToolExecutor(observation: obs);

      final lethalPreview = executor.execute(
        const BattleToolCall(
          name: GuardedBattleToolExecutor.simulateMovePreviewTool,
          args: {
            'actionId': 'strike-8',
            'assumedPlayerCardType': 'attack',
            'assumedPlayerStrength': 4,
          },
        ),
      );
      expect(lethalPreview.ok, isTrue);
      expect(lethalPreview.payload['damageToPlayer'], 6);
      expect(lethalPreview.payload['nextPlayerHp'], 0);
      expect(lethalPreview.payload['wouldDefeatPlayer'], isTrue);
      expect(lethalPreview.payload['damageToEnemy'], 3);
      expect(lethalPreview.payload['nextEnemyHp'], 5);
      expect(lethalPreview.payload['enemySurvives'], isTrue);

      final stunPreview = executor.execute(
        const BattleToolCall(
          name: GuardedBattleToolExecutor.simulateMovePreviewTool,
          args: {
            'actionId': 'stun-2',
            'assumedPlayerCardType': 'pass',
          },
        ),
      );
      expect(stunPreview.ok, isTrue);
      expect(stunPreview.payload['playerStunnedNextTurn'], isTrue);

      // Original observation remains untouched.
      expect(obs.playerHp, 6);
      expect(obs.enemyHp, 8);
    });

    test('rejects unknown tools and invalid simulation arguments', () {
      final obs = buildObservation();
      final executor = GuardedBattleToolExecutor(observation: obs);

      for (final badTool in ['reduce_player_hp', 'set_enemy_hp', 'win_game']) {
        final rejected = executor.execute(
          BattleToolCall(name: badTool, args: const {'amount': 999}),
        );
        expect(rejected.ok, isFalse);
        expect(rejected.errorCode, 'UNKNOWN_TOOL');
      }

      final badSimId = executor.execute(
        const BattleToolCall(
          name: GuardedBattleToolExecutor.simulateMovePreviewTool,
          args: {'actionId': 'cheat-move'},
        ),
      );
      expect(badSimId.ok, isFalse);
      expect(badSimId.errorCode, 'INVALID_ACTION_ID');

      final badStrength = executor.execute(
        const BattleToolCall(
          name: GuardedBattleToolExecutor.simulateMovePreviewTool,
          args: {
            'actionId': 'strike-8',
            'assumedPlayerStrength': 99,
          },
        ),
      );
      expect(badStrength.ok, isFalse);
      expect(badStrength.errorCode, 'INVALID_SIMULATION_ARGS');
      expect(executor.rejectedCallCount, 5);
    });

    test('propose_action accepts legal IDs and rejects hallucinated IDs', () {
      final obs = buildObservation();
      final executor = GuardedBattleToolExecutor(observation: obs);

      final illegal = executor.execute(
        const BattleToolCall(
          name: GuardedBattleToolExecutor.proposeActionTool,
          args: {'actionId': 'non_existent_card'},
        ),
      );
      expect(illegal.ok, isFalse);
      expect(illegal.errorCode, 'ILLEGAL_ACTION');
      expect(executor.acceptedActionId, isNull);

      final legal = executor.execute(
        const BattleToolCall(
          name: GuardedBattleToolExecutor.proposeActionTool,
          args: {'actionId': 'guard-4', 'rationale': 'Raise shield'},
        ),
      );
      expect(legal.ok, isTrue);
      expect(legal.acceptedActionId, 'guard-4');
      expect(executor.acceptedActionId, 'guard-4');
    });

    test('enforces per-turn tool call budget', () {
      final obs = buildObservation();
      final executor = GuardedBattleToolExecutor(
        observation: obs,
        maxToolCalls: 2,
      );

      expect(
        executor
            .execute(
              const BattleToolCall(
                name: GuardedBattleToolExecutor.getBattleStateTool,
              ),
            )
            .ok,
        isTrue,
      );
      expect(
        executor
            .execute(
              const BattleToolCall(
                name: GuardedBattleToolExecutor.getLegalActionsTool,
              ),
            )
            .ok,
        isTrue,
      );

      final overBudget = executor.execute(
        const BattleToolCall(
          name: GuardedBattleToolExecutor.proposeActionTool,
          args: {'actionId': 'strike-8'},
        ),
      );
      expect(overBudget.ok, isFalse);
      expect(overBudget.errorCode, 'TOOL_BUDGET_EXCEEDED');
    });
  });
}
