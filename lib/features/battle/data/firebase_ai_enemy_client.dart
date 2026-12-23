import 'package:firebase_ai/firebase_ai.dart';
import 'package:photalchemy/features/battle/domain/battle_tools.dart';
import 'package:photalchemy/features/battle/domain/tool_calling_enemy_policy.dart';

/// Firebase AI Logic adapter implementing [ToolCallingModelClient] via Gemini
/// function calling (`package:firebase_ai`).
class FirebaseAiToolCallingClient implements ToolCallingModelClient {
  FirebaseAiToolCallingClient({
    FirebaseAI? firebaseAi,
    this.modelName = defaultModelName,
    this.temperature = 0.0,
    this.maxOutputTokens = 512,
    this.thinkingBudget = 0,
  }) : _firebaseAi = firebaseAi;

  static const String defaultModelName = 'gemini-2.5-flash';

  final FirebaseAI? _firebaseAi;
  final String modelName;
  final double temperature;
  final int maxOutputTokens;
  final int thinkingBudget;

  /// Converts a provider-agnostic [BattleToolSpec] into a `firebase_ai`
  /// [FunctionDeclaration] with explicit required and optional parameters.
  static FunctionDeclaration toFunctionDeclaration(BattleToolSpec spec) {
    final parameters = <String, Schema>{};
    final optionalParameters = <String>[];

    for (final param in spec.parameters) {
      parameters[param.name] = switch (param.type) {
        BattleToolParamType.integer =>
          Schema.integer(description: param.description),
        BattleToolParamType.string when param.enumValues != null =>
          Schema.enumString(
            enumValues: param.enumValues!,
            description: param.description,
          ),
        BattleToolParamType.string =>
          Schema.string(description: param.description),
      };
      if (!param.required) {
        optionalParameters.add(param.name);
      }
    }

    return FunctionDeclaration(
      spec.name,
      spec.description,
      parameters: parameters,
      optionalParameters: optionalParameters,
    );
  }

  @override
  ToolCallingSession startSession({
    required String systemPrompt,
    required List<BattleToolSpec> tools,
  }) {
    final ai = _firebaseAi ?? FirebaseAI.googleAI();
    final declarations = tools.map(toFunctionDeclaration).toList();
    final allowedNames = tools.map((tool) => tool.name).toSet();

    final model = ai.generativeModel(
      model: modelName,
      generationConfig: GenerationConfig(
        temperature: temperature,
        maxOutputTokens: maxOutputTokens,
        thinkingConfig: ThinkingConfig.withThinkingBudget(thinkingBudget),
      ),
      tools: [Tool.functionDeclarations(declarations)],
      toolConfig: ToolConfig(
        functionCallingConfig: FunctionCallingConfig.any(allowedNames),
      ),
      systemInstruction: Content.system(systemPrompt),
    );

    return _FirebaseAiToolCallingSession(model.startChat());
  }
}

class _FirebaseAiToolCallingSession implements ToolCallingSession {
  _FirebaseAiToolCallingSession(this._chat);

  final ChatSession _chat;

  @override
  Future<ModelTurnResponse> sendUserMessage(String message) async {
    final response = await _chat.sendMessage(Content.text(message));
    return _mapResponse(response);
  }

  @override
  Future<ModelTurnResponse> sendToolResponses(
    List<BattleToolResult> results,
  ) async {
    final response = await _chat.sendMessage(
      Content.functionResponses(
        results
            .map(
              (result) => FunctionResponse(
                result.toolName,
                result.toResponseMap(),
                id: result.callId,
              ),
            )
            .toList(),
      ),
    );
    return _mapResponse(response);
  }

  ModelTurnResponse _mapResponse(GenerateContentResponse response) {
    final toolCalls = response.functionCalls
        .map(
          (call) => BattleToolCall(
            name: call.name,
            args: Map<String, Object?>.from(call.args),
            id: call.id,
          ),
        )
        .toList(growable: false);

    String? text;
    try {
      text = response.text;
    } on FirebaseAIException {
      text = null;
    }

    return ModelTurnResponse(
      toolCalls: toolCalls,
      text: text,
    );
  }
}
