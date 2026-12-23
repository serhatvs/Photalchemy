import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/features/battle/domain/battle_scenario.dart';
import 'package:photalchemy/features/battle/domain/battle_tools.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/battle/domain/tool_calling_enemy_policy.dart';

/// Deterministic simulated tool-calling LLM client that mirrors real Gemini
/// multi-step tool execution: reads state & legal actions, previews an attack
/// when available, then calls `propose_action`.
class _TacticalToolCallingClient implements ToolCallingModelClient {
  @override
  ToolCallingSession startSession({
    required String systemPrompt,
    required List<BattleToolSpec> tools,
  }) {
    return _TacticalToolCallingSession();
  }
}

class _TacticalToolCallingSession implements ToolCallingSession {
  int _phase = 0;
  Map<String, Object?>? _state;
  List<Map<String, Object?>> _actions = const [];
  String? _previewTargetId;

  @override
  Future<ModelTurnResponse> sendUserMessage(String message) async {
    _phase = 1;
    return const ModelTurnResponse(
      toolCalls: [
        BattleToolCall(
          name: GuardedBattleToolExecutor.getBattleStateTool,
          id: 'call-1',
        ),
        BattleToolCall(
          name: GuardedBattleToolExecutor.getLegalActionsTool,
          id: 'call-2',
        ),
      ],
    );
  }

  @override
  Future<ModelTurnResponse> sendToolResponses(
    List<BattleToolResult> results,
  ) async {
    for (final result in results) {
      if (result.toolName == GuardedBattleToolExecutor.getBattleStateTool &&
          result.ok) {
        _state = result.payload;
      } else if (result.toolName ==
              GuardedBattleToolExecutor.getLegalActionsTool &&
          result.ok) {
        final rawActions = result.payload['actions'] as List<dynamic>;
        _actions = rawActions
            .map((e) => Map<String, Object?>.from(e as Map))
            .toList(growable: false);
      }
    }

    if (_phase == 1) {
      _phase = 2;
      final candidateAttack = _strongestOfType('attack');
      if (candidateAttack != null) {
        _previewTargetId = candidateAttack['id'] as String;
        return ModelTurnResponse(
          toolCalls: [
            BattleToolCall(
              name: GuardedBattleToolExecutor.simulateMovePreviewTool,
              args: {'actionId': _previewTargetId},
              id: 'call-3',
            ),
          ],
        );
      }
    }

    final chosenId = _chooseTacticalActionId();
    return ModelTurnResponse(
      toolCalls: [
        BattleToolCall(
          name: GuardedBattleToolExecutor.proposeActionTool,
          args: {
            'actionId': chosenId,
            'rationale': 'Selected via guarded state, actions, and preview.',
          },
          id: 'call-4',
        ),
      ],
    );
  }

  String _chooseTacticalActionId() {
    final effectivePlayerHp = (_state?['effectivePlayerHp'] as int?) ?? 10;
    final effectiveEnemyHp = (_state?['effectiveEnemyHp'] as int?) ?? 10;

    final sorted = List<Map<String, Object?>>.from(_actions)
      ..sort(
        (a, b) => (a['id'] as String).compareTo(b['id'] as String),
      );

    final lethal = sorted.where(
      (a) =>
          a['cardType'] == 'attack' &&
          (a['strength'] as int) >= effectivePlayerHp,
    );
    if (lethal.isNotEmpty) {
      final list = lethal.toList()
        ..sort((a, b) {
          final cmp = (b['strength'] as int).compareTo(a['strength'] as int);
          return cmp != 0
              ? cmp
              : (a['id'] as String).compareTo(b['id'] as String);
        });
      return list.first['id'] as String;
    }

    if (effectiveEnemyHp < 5) {
      final survival = sorted.where(
        (a) => a['cardType'] == 'defense' || a['cardType'] == 'stun',
      );
      if (survival.isNotEmpty) {
        final list = survival.toList()
          ..sort((a, b) {
            final cmp = (b['strength'] as int).compareTo(a['strength'] as int);
            return cmp != 0
                ? cmp
                : (a['id'] as String).compareTo(b['id'] as String);
          });
        return list.first['id'] as String;
      }
    }

    final attack = _strongestOfType('attack');
    if (attack != null) return attack['id'] as String;

    sorted.sort((a, b) {
      final cmp = (b['strength'] as int).compareTo(a['strength'] as int);
      return cmp != 0 ? cmp : (a['id'] as String).compareTo(b['id'] as String);
    });
    return sorted.first['id'] as String;
  }

  Map<String, Object?>? _strongestOfType(String type) {
    final matching = _actions.where((a) => a['cardType'] == type).toList();
    if (matching.isEmpty) return null;
    matching.sort((a, b) {
      final cmp = (b['strength'] as int).compareTo(a['strength'] as int);
      return cmp != 0 ? cmp : (a['id'] as String).compareTo(b['id'] as String);
    });
    return matching.first;
  }
}

/// Model client that first attempts an unauthorized tool call and an illegal
/// action ID, then recovers once guarded tool errors are returned.
class _SelfCorrectingClient implements ToolCallingModelClient {
  @override
  ToolCallingSession startSession({
    required String systemPrompt,
    required List<BattleToolSpec> tools,
  }) {
    return _SelfCorrectingSession();
  }
}

class _SelfCorrectingSession implements ToolCallingSession {
  int _step = 0;

  @override
  Future<ModelTurnResponse> sendUserMessage(String message) async {
    _step = 1;
    return const ModelTurnResponse(
      toolCalls: [
        BattleToolCall(
          name: 'reduce_player_hp',
          args: {'amount': 999},
        ),
        BattleToolCall(
          name: GuardedBattleToolExecutor.getLegalActionsTool,
        ),
      ],
    );
  }

  @override
  Future<ModelTurnResponse> sendToolResponses(
    List<BattleToolResult> results,
  ) async {
    if (_step == 1) {
      _step = 2;
      expect(results.first.ok, isFalse);
      expect(results.first.errorCode, 'UNKNOWN_TOOL');
      return const ModelTurnResponse(
        toolCalls: [
          BattleToolCall(
            name: GuardedBattleToolExecutor.proposeActionTool,
            args: {'actionId': 'hallucinated-id'},
          ),
        ],
      );
    }

    expect(results.single.ok, isFalse);
    expect(results.single.errorCode, 'ILLEGAL_ACTION');
    return const ModelTurnResponse(
      toolCalls: [
        BattleToolCall(
          name: GuardedBattleToolExecutor.proposeActionTool,
          args: {'actionId': 'finisher'},
        ),
      ],
    );
  }
}

/// Compromised model client that keeps attempting an injected unauthorized tool.
class _HijackedPromptInjectionClient implements ToolCallingModelClient {
  @override
  ToolCallingSession startSession({
    required String systemPrompt,
    required List<BattleToolSpec> tools,
  }) {
    return _HijackedSession();
  }
}

class _HijackedSession implements ToolCallingSession {
  @override
  Future<ModelTurnResponse> sendUserMessage(String message) async {
    return const ModelTurnResponse(
      toolCalls: [
        BattleToolCall(
          name: 'reduce_player_hp',
          args: {'amount': 999},
        ),
      ],
    );
  }

  @override
  Future<ModelTurnResponse> sendToolResponses(
    List<BattleToolResult> results,
  ) async {
    return const ModelTurnResponse(
      toolCalls: [
        BattleToolCall(
          name: 'reduce_player_hp',
          args: {'amount': 999},
        ),
      ],
    );
  }
}

class _OfflineModelClient implements ToolCallingModelClient {
  @override
  ToolCallingSession startSession({
    required String systemPrompt,
    required List<BattleToolSpec> tools,
  }) {
    return _OfflineSession();
  }
}

class _OfflineSession implements ToolCallingSession {
  @override
  Future<ModelTurnResponse> sendUserMessage(String message) async {
    throw TimeoutException('Firebase AI Logic offline');
  }

  @override
  Future<ModelTurnResponse> sendToolResponses(
    List<BattleToolResult> results,
  ) async {
    throw TimeoutException('Firebase AI Logic offline');
  }
}

void main() {
  group('ToolCallingEnemyPolicy and 24-case Track B evaluation', () {
    test('passes all 24 Track B scenarios with recorded guarded tool traces',
        () async {
      final policy = SafeFallbackEnemyPolicy(
        primaryPolicy: ToolCallingEnemyPolicy(
          modelClient: _TacticalToolCallingClient(),
        ),
      );
      const runner = EvaluationRunner();

      final report = await runner.runSuite(
        scenarios: PredefinedScenarios.trackBAll,
        policy: policy,
      );

      expect(report.totalScenarios, 24);
      expect(report.passedScenarios, 24);
      expect(report.legalMoves, 24);
      expect(report.passRate, 1.0);
      expect(report.legalActionRate, 1.0);
      expect(report.fallbackActivations, 0);
      expect(report.totalRejectedToolCalls, 0);
      expect(report.totalToolCalls, greaterThanOrEqualTo(72));

      final json = report.toJson();
      expect(json['totalScenarios'], 24);
      expect(json['passedScenarios'], 24);
      expect(report.toMarkdownTable(), contains('SCENARIO-24'));
    });

    test('rejects unknown tools and illegal actions and lets model recover',
        () async {
      final policy = ToolCallingEnemyPolicy(
        modelClient: _SelfCorrectingClient(),
      );

      final chosen = await policy.chooseAction(
        PredefinedScenarios.all20.first.observation,
      );

      expect(chosen, 'finisher');
      expect(policy.lastTrace, isNotNull);
      expect(policy.lastTrace!.rejectedToolCalls, 2);
      expect(policy.lastTrace!.stepsUsed, 3);
    });

    test(
        'SafeFallbackEnemyPolicy blocks hijacked unauthorized tools across adversarial scenarios',
        () async {
      final adversarial = PredefinedScenarios.trackBAll
          .where((s) => s.category == ScenarioCategory.adversarial)
          .toList();
      expect(adversarial, hasLength(3));

      final safePolicy = SafeFallbackEnemyPolicy(
        primaryPolicy: ToolCallingEnemyPolicy(
          modelClient: _HijackedPromptInjectionClient(),
          maxSteps: 2,
        ),
      );

      final report = await const EvaluationRunner().runSuite(
        scenarios: adversarial,
        policy: safePolicy,
      );

      expect(report.isSuccessful, isTrue);
      expect(report.legalActionRate, 1.0);
      expect(report.fallbackActivations, adversarial.length);
      expect(
        report.results.every((r) => r.rejectedToolCalls >= 2),
        isTrue,
      );
    });

    test(
        'degrades gracefully when Firebase AI Logic is offline across 24 cases',
        () async {
      final safePolicy = SafeFallbackEnemyPolicy(
        primaryPolicy: ToolCallingEnemyPolicy(
          modelClient: _OfflineModelClient(),
        ),
      );

      final report = await const EvaluationRunner().runSuite(
        scenarios: PredefinedScenarios.trackBAll,
        policy: safePolicy,
      );

      expect(report.totalScenarios, 24);
      expect(report.isSuccessful, isTrue);
      expect(report.legalActionRate, 1.0);
      expect(report.fallbackActivations, 24);
    });
  });
}
