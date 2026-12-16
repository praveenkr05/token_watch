import 'package:material_ui/material_ui.dart';
import 'package:token_watch/domain/engine/provider_registry.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/source_mode.dart';
import 'package:token_watch/providers/anthropic_provider.dart';
import 'package:token_watch/providers/base_provider.dart';
import 'package:token_watch/providers/chutes_provider.dart';
import 'package:token_watch/providers/copilot_provider.dart';
import 'package:token_watch/providers/deepseek_provider.dart';
import 'package:token_watch/providers/google_provider.dart';
import 'package:token_watch/providers/moonshot_provider.dart';
import 'package:token_watch/providers/openai_provider.dart';
import 'package:token_watch/providers/openrouter_provider.dart';
import 'package:token_watch/providers/xai_provider.dart';
import 'package:token_watch/providers/zai_provider.dart';

/// Single self-contained registration entry for a provider adapter.
///
/// Adding a new provider only requires implementing [ProviderAdapter] with
/// its own [ProviderManifestEntry] and appending it to [kProviderManifest].
class ProviderManifestEntry {
  final ProviderDescriptor descriptor;
  final ProviderAdapter Function() factory;

  const ProviderManifestEntry({
    required this.descriptor,
    required this.factory,
  });
}

/// Central manifest of all built-in Token Watch provider adapters.
final List<ProviderManifestEntry> kProviderManifest = [
  ProviderManifestEntry(
    descriptor: const ProviderDescriptor(
      id: ProviderId.openai,
      name: 'openai',
      displayName: 'OpenAI',
      icon: Icons.smart_toy_outlined,
      defaultSource: SourceMode.api,
      availableSources: [SourceMode.api],
      apiUrl: 'https://api.openai.com/v1/organization/usage/completions',
      capabilities: OpenAIProvider.providerCapabilities,
      pricing: {
        'gpt-4o_input': 0.0025,
        'gpt-4o_output': 0.01,
        'gpt-4o-mini_input': 0.00015,
        'gpt-4o-mini_output': 0.0006,
        'o3-mini_input': 0.0011,
        'o3-mini_output': 0.0044,
        'gpt-4_input': 0.03,
        'gpt-4_output': 0.06,
        'gpt-3.5-turbo_input': 0.0005,
        'gpt-3.5-turbo_output': 0.0015,
      },
    ),
    factory: () => OpenAIProvider(),
  ),
  ProviderManifestEntry(
    descriptor: const ProviderDescriptor(
      id: ProviderId.anthropic,
      name: 'anthropic',
      displayName: 'Anthropic',
      icon: Icons.psychology_outlined,
      defaultSource: SourceMode.api,
      availableSources: [SourceMode.api],
      apiUrl:
          'https://api.anthropic.com/v1/organizations/usage_report/messages',
      capabilities: AnthropicProvider.providerCapabilities,
      pricing: {
        'claude-3-7-sonnet_input': 0.003,
        'claude-3-7-sonnet_output': 0.015,
        'claude-3-5-sonnet_input': 0.003,
        'claude-3-5-sonnet_output': 0.015,
        'claude-3-5-haiku_input': 0.0008,
        'claude-3-5-haiku_output': 0.004,
        'claude-3-opus_input': 0.015,
        'claude-3-opus_output': 0.075,
      },
    ),
    factory: () => AnthropicProvider(),
  ),
  ProviderManifestEntry(
    descriptor: const ProviderDescriptor(
      id: ProviderId.google,
      name: 'google',
      displayName: 'Google',
      icon: Icons.auto_awesome_outlined,
      defaultSource: SourceMode.api,
      availableSources: [SourceMode.api],
      apiUrl: 'https://generativelanguage.googleapis.com/v1beta/models',
      capabilities: GoogleProvider.providerCapabilities,
      pricing: {
        'gemini-2.5-pro_input': 0.00125,
        'gemini-2.5-pro_output': 0.01,
        'gemini-2.5-flash_input': 0.00015,
        'gemini-2.5-flash_output': 0.0006,
        'gemini-2.0-flash_input': 0.0001,
        'gemini-2.0-flash_output': 0.0004,
        'gemini-1.5-pro_input': 0.00125,
        'gemini-1.5-pro_output': 0.005,
      },
    ),
    factory: () => GoogleProvider(),
  ),
  ProviderManifestEntry(
    descriptor: const ProviderDescriptor(
      id: ProviderId.copilot,
      name: 'copilot',
      displayName: 'Copilot',
      icon: Icons.code_outlined,
      defaultSource: SourceMode.api,
      availableSources: [SourceMode.api],
      apiUrl: 'https://api.github.com/orgs/{org}/copilot/billing',
      capabilities: CopilotProvider.providerCapabilities,
      pricing: {
        'copilot_individual': 10.0,
        'copilot_business': 19.0,
        'copilot_enterprise': 39.0,
      },
    ),
    factory: () => CopilotProvider(),
  ),
  ProviderManifestEntry(
    descriptor: const ProviderDescriptor(
      id: ProviderId.openrouter,
      name: 'openrouter',
      displayName: 'OpenRouter',
      icon: Icons.route_outlined,
      defaultSource: SourceMode.api,
      availableSources: [SourceMode.api],
      apiUrl: 'https://openrouter.ai/api/v1/key',
      capabilities: OpenRouterProvider.providerCapabilities,
      pricing: {},
    ),
    factory: () => OpenRouterProvider(),
  ),
  ProviderManifestEntry(
    descriptor: const ProviderDescriptor(
      id: ProviderId.deepseek,
      name: 'deepseek',
      displayName: 'DeepSeek',
      icon: Icons.search_outlined,
      defaultSource: SourceMode.api,
      availableSources: [SourceMode.api],
      apiUrl: 'https://api.deepseek.com/user/balance',
      capabilities: DeepSeekProvider.providerCapabilities,
      pricing: {
        'deepseek-chat_input': 0.00027,
        'deepseek-chat_output': 0.0011,
        'deepseek-reasoner_input': 0.00055,
        'deepseek-reasoner_output': 0.00219,
      },
    ),
    factory: () => DeepSeekProvider(),
  ),
  ProviderManifestEntry(
    descriptor: XaiProvider().descriptor,
    factory: () => XaiProvider(),
  ),
  ProviderManifestEntry(
    descriptor: MoonshotProvider().descriptor,
    factory: () => MoonshotProvider(),
  ),
  ProviderManifestEntry(
    descriptor: ZaiProvider().descriptor,
    factory: () => ZaiProvider(),
  ),
  ProviderManifestEntry(
    descriptor: ChutesProvider().descriptor,
    factory: () => ChutesProvider(),
  ),
];
