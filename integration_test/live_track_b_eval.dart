import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:photalchemy/features/battle/data/firebase_ai_enemy_client.dart';
import 'package:photalchemy/features/battle/domain/battle_scenario.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/battle/domain/tool_calling_enemy_policy.dart';

const bool _runLiveTrackBEval = bool.fromEnvironment('RUN_LIVE_TRACK_B_EVAL');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Live Firebase AI Logic 24-case Track B evaluation',
    (tester) async {
      await Firebase.initializeApp();

      final primaryPolicy = ToolCallingEnemyPolicy(
        modelClient: FirebaseAiToolCallingClient(),
      );
      final safePolicy = SafeFallbackEnemyPolicy(
        primaryPolicy: primaryPolicy,
        fallbackPolicy: const HeuristicEnemyPolicy(),
        timeout: const Duration(seconds: 20),
      );

      const runner = EvaluationRunner();
      final scenarios = PredefinedScenarios.trackBAll;
      final results = <ScenarioEvaluationResult>[];
      final failedIds = <String>[];
      var passed = 0;
      var legal = 0;

      for (var i = 0; i < scenarios.length; i++) {
        if (i > 0) {
          await Future<void>.delayed(const Duration(seconds: 3));
        }

        final scenario = scenarios[i];
        final singleReport = await runner.runSuite(
          scenarios: [scenario],
          policy: safePolicy,
        );
        final row = singleReport.results.single;
        results.add(row);
        if (row.isLegal) legal++;
        if (row.passed) {
          passed++;
        } else {
          failedIds.add(scenario.id);
        }

        debugPrint('TRACK_B_ROW:${jsonEncode(row.toJson())}');
      }

      final report = EvaluationReport(
        totalScenarios: scenarios.length,
        passedScenarios: passed,
        legalMoves: legal,
        failedScenarioIds: failedIds,
        results: results,
      );

      final summary = {
        'model': FirebaseAiToolCallingClient.defaultModelName,
        'totalScenarios': report.totalScenarios,
        'passedScenarios': report.passedScenarios,
        'legalMoves': report.legalMoves,
        'passRate': report.passRate,
        'legalActionRate': report.legalActionRate,
        'fallbackActivations': report.fallbackActivations,
        'totalToolCalls': report.totalToolCalls,
        'totalRejectedToolCalls': report.totalRejectedToolCalls,
        'failedScenarioIds': report.failedScenarioIds,
      };
      debugPrint('TRACK_B_SUMMARY:${jsonEncode(summary)}');
      for (final line in report.toMarkdownTable().split('\n')) {
        if (line.trim().isNotEmpty) {
          debugPrint('TRACK_B_MD:$line');
        }
      }

      expect(report.totalScenarios, 24);
      expect(report.legalActionRate, 1.0);
    },
    skip: !_runLiveTrackBEval,
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
