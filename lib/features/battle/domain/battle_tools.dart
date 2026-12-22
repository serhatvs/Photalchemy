import 'dart:math' as math;

import 'package:photalchemy/features/battle/domain/battle_engine.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';

/// Supported parameter types exposed to tool-calling LLM backends.
enum BattleToolParamType { string, integer }

/// Schema specification for a single parameter of a guarded battle tool.
class BattleToolParameter {
  const BattleToolParameter({
    required this.name,
    required this.type,
    required this.description,
    this.required = true,
    this.enumValues,
  });

  final String name;
  final BattleToolParamType type;
  final String description;
  final bool required;
  final List<String>? enumValues;
}

/// Declarative specification of a whitelisted battle tool.
class BattleToolSpec {
  const BattleToolSpec({
    required this.name,
    required this.description,
    this.parameters = const [],
  });

  final String name;
  final String description;
  final List<BattleToolParameter> parameters;
}

/// Model-initiated invocation of a battle tool.
class BattleToolCall {
  const BattleToolCall({
    required this.name,
    this.args = const {},
    this.id,
  });

  final String name;
  final Map<String, Object?> args;
  final String? id;
}

/// Structured result returned by [GuardedBattleToolExecutor].
class BattleToolResult {
  const BattleToolResult({
    required this.toolName,
    required this.ok,
    this.payload = const {},
    this.errorCode,
    this.errorMessage,
    this.acceptedActionId,
    this.callId,
  });

  final String toolName;
  final bool ok;
  final Map<String, Object?> payload;
  final String? errorCode;
  final String? errorMessage;
  final String? acceptedActionId;
  final String? callId;

  Map<String, Object?> toResponseMap() => {
        'ok': ok,
        if (ok) ...payload,
        if (!ok && errorCode != null) 'errorCode': errorCode,
        if (!ok && errorMessage != null) 'errorMessage': errorMessage,
      };
}

/// Audit log entry for a single tool invocation during one enemy turn.
class BattleToolTraceEntry {
  const BattleToolTraceEntry({
    required this.step,
    required this.toolName,
    required this.args,
    required this.ok,
    this.errorCode,
  });

  final int step;
  final String toolName;
  final Map<String, Object?> args;
  final bool ok;
  final String? errorCode;

  Map<String, Object?> toJson() => {
        'step': step,
        'toolName': toolName,
        'args': args,
        'ok': ok,
        if (errorCode != null) 'errorCode': errorCode,
      };
}

/// Executes only whitelisted, read-only/proposal battle tools against a
/// sanitized [EnemyObservation]. Never mutates live [BattleState].
class GuardedBattleToolExecutor {
  GuardedBattleToolExecutor({
    required this.observation,
    this.battleEngine = const BattleEngine(),
    this.maxToolCalls = 6,
  }) : assert(maxToolCalls > 0, 'maxToolCalls must be positive');

  static const String getBattleStateTool = 'get_battle_state';
  static const String getLegalActionsTool = 'get_legal_actions';
  static const String simulateMovePreviewTool = 'simulate_move_preview';
  static const String proposeActionTool = 'propose_action';

  static const Set<String> allowedToolNames = {
    getBattleStateTool,
    getLegalActionsTool,
    simulateMovePreviewTool,
    proposeActionTool,
  };

  static const List<BattleToolSpec> toolSpecs = [
    BattleToolSpec(
      name: getBattleStateTool,
      description:
          'Read the sanitized current battle state (HP, shields, stun flags, turn number, and last observed player card).',
    ),
    BattleToolSpec(
      name: getLegalActionsTool,
      description:
          'List all legal enemy actions currently permitted for this turn.',
    ),
    BattleToolSpec(
      name: simulateMovePreviewTool,
      description:
          'Simulate a deterministic turn preview using the battle engine for one legal enemy action ID against an assumed player response without mutating live game state.',
      parameters: [
        BattleToolParameter(
          name: 'actionId',
          type: BattleToolParamType.string,
          description: 'Exact legal enemy action ID from get_legal_actions.',
          required: true,
        ),
        BattleToolParameter(
          name: 'assumedPlayerCardType',
          type: BattleToolParamType.string,
          description:
              'Assumed player card type for preview (defaults to attack).',
          required: false,
          enumValues: ['attack', 'defense', 'stun', 'reflect', 'pass'],
        ),
        BattleToolParameter(
          name: 'assumedPlayerStrength',
          type: BattleToolParamType.integer,
          description:
              'Assumed player card strength between 1 and 10 (defaults to 3).',
          required: false,
        ),
      ],
    ),
    BattleToolSpec(
      name: proposeActionTool,
      description:
          'Submit the final chosen legal actionId for this turn. Must match an exact ID returned by get_legal_actions.',
      parameters: [
        BattleToolParameter(
          name: 'actionId',
          type: BattleToolParamType.string,
          description: 'Exact chosen legal enemy action ID.',
          required: true,
        ),
        BattleToolParameter(
          name: 'rationale',
          type: BattleToolParamType.string,
          description: 'Short tactical reason for selecting this action.',
          required: false,
        ),
      ],
    ),
  ];

  final EnemyObservation observation;
  final BattleEngine battleEngine;
  final int maxToolCalls;

  final List<BattleToolTraceEntry> _trace = [];
  int _rejectedCallCount = 0;
  String? _acceptedActionId;

  List<BattleToolTraceEntry> get trace => List.unmodifiable(_trace);
  int get rejectedCallCount => _rejectedCallCount;
  String? get acceptedActionId => _acceptedActionId;

  BattleToolResult execute(BattleToolCall call) {
    final sanitizedArgs = Map<String, Object?>.unmodifiable(
      Map<String, Object?>.from(call.args),
    );
    final stepNumber = _trace.length + 1;

    if (_trace.length >= maxToolCalls) {
      return _recordRejected(
        step: stepNumber,
        toolName: call.name,
        args: sanitizedArgs,
        callId: call.id,
        errorCode: 'TOOL_BUDGET_EXCEEDED',
        errorMessage: 'Exceeded maximum of $maxToolCalls tool calls per turn.',
      );
    }

    if (!allowedToolNames.contains(call.name)) {
      return _recordRejected(
        step: stepNumber,
        toolName: call.name,
        args: sanitizedArgs,
        callId: call.id,
        errorCode: 'UNKNOWN_TOOL',
        errorMessage:
            'Tool "${call.name}" is not in the permitted battle toolset.',
      );
    }

    switch (call.name) {
      case getBattleStateTool:
        return _recordSuccess(
          step: stepNumber,
          toolName: call.name,
          args: sanitizedArgs,
          callId: call.id,
          payload: {
            'turnNumber': observation.turnNumber,
            'enemyHp': observation.enemyHp,
            'enemyShield': observation.enemyShield,
            'enemyStunned': observation.enemyStunned,
            'effectiveEnemyHp': observation.enemyHp + observation.enemyShield,
            'playerHp': observation.playerHp,
            'playerShield': observation.playerShield,
            'playerStunned': observation.playerStunned,
            'effectivePlayerHp':
                observation.playerHp + observation.playerShield,
            if (observation.lastObservedPlayerCard != null)
              'lastObservedPlayerCard':
                  observation.lastObservedPlayerCard!.name,
          },
        );

      case getLegalActionsTool:
        return _recordSuccess(
          step: stepNumber,
          toolName: call.name,
          args: sanitizedArgs,
          callId: call.id,
          payload: {
            'actions': observation.legalActions.map((a) => a.toJson()).toList(),
          },
        );

      case simulateMovePreviewTool:
        return _executeSimulateMovePreview(
          step: stepNumber,
          call: call,
          sanitizedArgs: sanitizedArgs,
        );

      case proposeActionTool:
        return _executeProposeAction(
          step: stepNumber,
          call: call,
          sanitizedArgs: sanitizedArgs,
        );

      default:
        return _recordRejected(
          step: stepNumber,
          toolName: call.name,
          args: sanitizedArgs,
          callId: call.id,
          errorCode: 'UNKNOWN_TOOL',
          errorMessage: 'Unsupported tool "${call.name}".',
        );
    }
  }

  BattleToolResult _executeSimulateMovePreview({
    required int step,
    required BattleToolCall call,
    required Map<String, Object?> sanitizedArgs,
  }) {
    final actionId = call.args['actionId'];
    if (actionId is! String || actionId.trim().isEmpty) {
      return _recordRejected(
        step: step,
        toolName: call.name,
        args: sanitizedArgs,
        callId: call.id,
        errorCode: 'INVALID_SIMULATION_ARGS',
        errorMessage: 'actionId must be a non-empty string.',
      );
    }

    final LegalEnemyAction enemyAction;
    try {
      enemyAction = validateEnemyAction(observation, actionId);
    } on ArgumentError {
      return _recordRejected(
        step: step,
        toolName: call.name,
        args: sanitizedArgs,
        callId: call.id,
        errorCode: 'INVALID_ACTION_ID',
        errorMessage: 'actionId "$actionId" is not a legal enemy action.',
      );
    }

    final rawPlayerType = call.args['assumedPlayerCardType'];
    final rawPlayerStrength = call.args['assumedPlayerStrength'];
    final int assumedStrength;
    if (rawPlayerStrength == null) {
      assumedStrength = 3;
    } else if (rawPlayerStrength is int &&
        rawPlayerStrength >= 1 &&
        rawPlayerStrength <= 10) {
      assumedStrength = rawPlayerStrength;
    } else if (rawPlayerStrength is num &&
        rawPlayerStrength == rawPlayerStrength.toInt() &&
        rawPlayerStrength >= 1 &&
        rawPlayerStrength <= 10) {
      assumedStrength = rawPlayerStrength.toInt();
    } else {
      return _recordRejected(
        step: step,
        toolName: call.name,
        args: sanitizedArgs,
        callId: call.id,
        errorCode: 'INVALID_SIMULATION_ARGS',
        errorMessage: 'assumedPlayerStrength must be an integer in 1..10.',
      );
    }

    LegalEnemyAction? assumedPlayerAction;
    final playerTypeName = rawPlayerType ?? 'attack';
    if (playerTypeName is! String) {
      return _recordRejected(
        step: step,
        toolName: call.name,
        args: sanitizedArgs,
        callId: call.id,
        errorCode: 'INVALID_SIMULATION_ARGS',
        errorMessage: 'assumedPlayerCardType must be a string.',
      );
    }
    if (playerTypeName != 'pass') {
      final CardType parsedType;
      try {
        parsedType = CardType.values.byName(playerTypeName);
      } catch (_) {
        return _recordRejected(
          step: step,
          toolName: call.name,
          args: sanitizedArgs,
          callId: call.id,
          errorCode: 'INVALID_SIMULATION_ARGS',
          errorMessage: 'Unknown assumedPlayerCardType "$playerTypeName".',
        );
      }
      assumedPlayerAction = LegalEnemyAction(
        id: 'preview-player-${parsedType.name}',
        cardType: parsedType,
        strength: assumedStrength,
        effectDescription: 'Simulated player ${parsedType.name}',
      );
    }

    final snapshotState = BattleState(
      turnNumber: math.max(1, observation.turnNumber),
      player: BattleCombatant(
        hp: observation.playerHp,
        maxHp: math.max(1, observation.playerHp),
        shield: observation.playerShield,
        isStunned: observation.playerStunned,
      ),
      enemy: BattleCombatant(
        hp: observation.enemyHp,
        maxHp: math.max(1, observation.enemyHp),
        shield: observation.enemyShield,
        isStunned: observation.enemyStunned,
      ),
      lastPlayerCardType: observation.lastObservedPlayerCard,
    );

    if (snapshotState.isGameOver) {
      return _recordRejected(
        step: step,
        toolName: call.name,
        args: sanitizedArgs,
        callId: call.id,
        errorCode: 'GAME_ALREADY_OVER',
        errorMessage: 'Cannot simulate a move on an already finished state.',
      );
    }

    final nextState = battleEngine.resolveTurn(
      state: snapshotState,
      playerAction: assumedPlayerAction,
      enemyAction: enemyAction,
    );
    final turn = nextState.history.last;

    return _recordSuccess(
      step: step,
      toolName: call.name,
      args: sanitizedArgs,
      callId: call.id,
      payload: {
        'actionId': enemyAction.id,
        'damageToPlayer': turn.damageToPlayer,
        'damageToEnemy': turn.damageToEnemy,
        'nextPlayerHp': nextState.player.hp,
        'nextPlayerShield': nextState.player.shield,
        'nextEnemyHp': nextState.enemy.hp,
        'nextEnemyShield': nextState.enemy.shield,
        'playerStunnedNextTurn': nextState.player.isStunned,
        'wouldDefeatPlayer': nextState.player.isDefeated,
        'enemySurvives': !nextState.enemy.isDefeated,
      },
    );
  }

  BattleToolResult _executeProposeAction({
    required int step,
    required BattleToolCall call,
    required Map<String, Object?> sanitizedArgs,
  }) {
    final actionId = call.args['actionId'];
    if (actionId is! String || actionId.trim().isEmpty) {
      return _recordRejected(
        step: step,
        toolName: call.name,
        args: sanitizedArgs,
        callId: call.id,
        errorCode: 'ILLEGAL_ACTION',
        errorMessage: 'actionId must be a non-empty legal action identifier.',
      );
    }

    final LegalEnemyAction legal;
    try {
      legal = validateEnemyAction(observation, actionId);
    } on ArgumentError {
      return _recordRejected(
        step: step,
        toolName: call.name,
        args: sanitizedArgs,
        callId: call.id,
        errorCode: 'ILLEGAL_ACTION',
        errorMessage:
            'Proposed action "$actionId" is not in the permitted action set.',
      );
    }

    _acceptedActionId = legal.id;
    return _recordSuccess(
      step: step,
      toolName: call.name,
      args: sanitizedArgs,
      callId: call.id,
      acceptedActionId: legal.id,
      payload: {
        'status': 'accepted',
        'actionId': legal.id,
        'cardType': legal.cardType.name,
        'strength': legal.strength,
      },
    );
  }

  BattleToolResult _recordSuccess({
    required int step,
    required String toolName,
    required Map<String, Object?> args,
    required String? callId,
    required Map<String, Object?> payload,
    String? acceptedActionId,
  }) {
    _trace.add(
      BattleToolTraceEntry(
        step: step,
        toolName: toolName,
        args: args,
        ok: true,
      ),
    );
    return BattleToolResult(
      toolName: toolName,
      ok: true,
      payload: payload,
      acceptedActionId: acceptedActionId,
      callId: callId,
    );
  }

  BattleToolResult _recordRejected({
    required int step,
    required String toolName,
    required Map<String, Object?> args,
    required String? callId,
    required String errorCode,
    required String errorMessage,
  }) {
    _rejectedCallCount += 1;
    _trace.add(
      BattleToolTraceEntry(
        step: step,
        toolName: toolName,
        args: args,
        ok: false,
        errorCode: errorCode,
      ),
    );
    return BattleToolResult(
      toolName: toolName,
      ok: false,
      errorCode: errorCode,
      errorMessage: errorMessage,
      callId: callId,
    );
  }
}
