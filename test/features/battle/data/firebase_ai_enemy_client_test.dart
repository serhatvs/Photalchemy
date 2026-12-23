import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/features/battle/data/firebase_ai_enemy_client.dart';
import 'package:photalchemy/features/battle/domain/battle_tools.dart';

void main() {
  test('converts GuardedBattleToolExecutor specs to FunctionDeclarations', () {
    final declarations = GuardedBattleToolExecutor.toolSpecs
        .map(FirebaseAiToolCallingClient.toFunctionDeclaration)
        .toList();

    expect(declarations.map((d) => d.name), [
      'get_battle_state',
      'get_legal_actions',
      'simulate_move_preview',
      'propose_action',
    ]);

    final previewJson = declarations[2].toJson();
    final parameters = previewJson['parameters'] as Map<String, Object?>;
    final properties = parameters['properties'] as Map<String, Object?>;
    expect(
      properties.keys,
      containsAll([
        'actionId',
        'assumedPlayerCardType',
        'assumedPlayerStrength',
      ]),
    );
    expect(parameters['required'], ['actionId']);

    final proposeJson = declarations[3].toJson();
    final proposeParams = proposeJson['parameters'] as Map<String, Object?>;
    expect(proposeParams['required'], ['actionId']);
  });
}
