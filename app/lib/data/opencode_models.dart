import 'models.dart';

/// OpenCode Go's model discovery endpoint can answer 403 to a key that is valid
/// for chat but not allowed to list models. Keep the public catalog locally so
/// the picker still works and the person can choose a real model ID.
const openCodeGoModels = <ModelInfo>[
  ModelInfo(id: 'deepseek-v4.1-flash', label: 'DeepSeek V4.1 Flash'),
  ModelInfo(id: 'deepseek-v4-pro', label: 'DeepSeek V4 Pro'),
  ModelInfo(id: 'kimi-k3', label: 'Kimi K3'),
  ModelInfo(id: 'kimi-k3.1-pro', label: 'Kimi K3.1 Pro'),
  ModelInfo(id: 'glm-5.4', label: 'GLM-5.4'),
  ModelInfo(id: 'glm-5.3', label: 'GLM-5.3'),
  ModelInfo(id: 'glm-5.3-flash', label: 'GLM-5.3 Flash'),
  ModelInfo(id: 'qwen4-max', label: 'Qwen4 Max'),
  ModelInfo(id: 'qwen3.8-max', label: 'Qwen3.8 Max'),
  ModelInfo(id: 'qwen3.8-flash', label: 'Qwen3.8 Flash'),
  ModelInfo(id: 'qwen3.7-plus', label: 'Qwen3.7 Plus'),
  ModelInfo(id: 'minimax-m4', label: 'MiniMax M4'),
  ModelInfo(id: 'minimax-m3', label: 'MiniMax M3'),
  ModelInfo(id: 'minimax-m3.1-flash', label: 'MiniMax M3.1 Flash'),
  ModelInfo(id: 'minimax-m2.7', label: 'MiniMax M2.7'),
  ModelInfo(id: 'grok-4.7', label: 'Grok 4.7'),
  ModelInfo(id: 'gpt-6-luna', label: 'GPT-6 Luna'),
  ModelInfo(id: 'gpt-5.6-luna', label: 'GPT-5.6 Luna'),
  ModelInfo(id: 'claude-haiku-5-5', label: 'Claude Haiku 5.5'),
  ModelInfo(id: 'gemini-4-argon', label: 'Gemini 4 Argon'),
  ModelInfo(id: 'gemini-4-argon-contributor', label: 'Gemini 4 Argon Contributor'),
  ModelInfo(id: 'mimo-v2.6-pro', label: 'MiMo V2.6 Pro'),
  ModelInfo(id: 'mimo-v2.6-flash', label: 'MiMo V2.6 Flash'),
  ModelInfo(id: 'mimo-v2.5-pro', label: 'MiMo V2.5 Pro'),
  ModelInfo(id: 'mimo-v2.5', label: 'MiMo V2.5'),
  ModelInfo(id: 'hy4', label: 'Hy4'),
  ModelInfo(id: 'hy4-flash', label: 'Hy4 Flash'),
  ModelInfo(id: 'hy4-preview', label: 'Hy4 Preview'),
  ModelInfo(id: 'hy3', label: 'Hy3'),
  ModelInfo(id: 'step-5', label: 'Step 5'),
  ModelInfo(id: 'step-5-preview', label: 'Step 5 Preview'),
  ModelInfo(id: 'longcat-2.5', label: 'LongCat 2.5'),
  ModelInfo(id: 'longcat-2.0', label: 'LongCat 2.0'),
  ModelInfo(id: 'muse-spark-1.3-contributor', label: 'Muse Spark 1.3 Contributor'),
  ModelInfo(id: 'muse-spark-1.2-contributor', label: 'Muse Spark 1.2 Contributor'),
  ModelInfo(id: 'muse-ember-1.1-free', label: 'Muse Ember 1.1 Free'),
  ModelInfo(id: 'space-bunny', label: 'Space Bunny'),
  ModelInfo(id: 'subq-savant-1.4-free', label: 'SubQ Savant 1.4 Free'),
  ModelInfo(id: 'beam-contributor', label: 'Beam Contributor'),
  ModelInfo(id: 'beam-free', label: 'Beam Free'),
  ModelInfo(id: 'iceman-contributor-free', label: 'Iceman Contributor Free'),
  ModelInfo(id: 'longcat-2.5-free', label: 'LongCat 2.5 Free'),
  ModelInfo(id: 'longcat-2.5-preview-free', label: 'LongCat 2.5 Preview Free'),
  ModelInfo(id: 'minimax-m3.1-flash-free', label: 'MiniMax M3.1 Flash Free'),
  ModelInfo(id: 'step-5-preview-free', label: 'Step 5 Preview Free'),
  ModelInfo(id: 'cat-jam-free', label: 'Cat Jam Free'),
  ModelInfo(id: 'crouton-alpha-free', label: 'Crouton Alpha Free'),
  ModelInfo(id: 'hungerg-free', label: 'HungerG Free'),
  ModelInfo(id: 'glm-5.2', label: 'GLM-5.2'),
];

bool isOpenCodeGoBase(String base) {
  final uri = Uri.tryParse(base);
  if (uri == null || uri.scheme != 'https' || uri.host.toLowerCase() != 'opencode.ai') return false;
  final path = uri.path.replaceAll(RegExp(r'/+$'), '');
  return path == '/inference/go' || path.startsWith('/inference/go/');
}
