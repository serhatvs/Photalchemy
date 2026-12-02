# Track B — Enemy-agent evaluation

**Owner:** Kadir Zongur (collaborates with Serhat on tools and safeguards).

The initial 20 predefined scenarios (`PredefinedScenarios.all20`) and deterministic `EvaluationRunner` scaffold are implemented in [`lib/features/battle/domain/battle_scenario.dart`](../lib/features/battle/domain/battle_scenario.dart). Connecting a live tool-calling LLM enemy agent and recording full P2 evaluation results in this workspace remain P2 deliverables; no live LLM evaluation metrics exist yet.

Each scenario should specify sanitized battle state, available legal actions/tools, expected action or invariant, and what constitutes success/failure. Cover normal tactics, invalid arguments, empty options, timeouts, tool errors, prompt injection and inconsistent model responses.

Suggested eventual results: tool-selection accuracy, legal-action rate, state-transition validity, response latency, and representative failure cases. Compare the agent with a deterministic baseline where possible. **The battle engine validates and applies changes; never let LLM text mutate trusted game state directly.**
