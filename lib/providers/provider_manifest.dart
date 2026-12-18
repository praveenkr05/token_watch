import 'package:token_watch/domain/engine/provider_registry.dart';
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
    descriptor: OpenAIProvider().descriptor,
    factory: () => OpenAIProvider(),
  ),
  ProviderManifestEntry(
    descriptor: AnthropicProvider().descriptor,
    factory: () => AnthropicProvider(),
  ),
  ProviderManifestEntry(
    descriptor: GoogleProvider().descriptor,
    factory: () => GoogleProvider(),
  ),
  ProviderManifestEntry(
    descriptor: CopilotProvider().descriptor,
    factory: () => CopilotProvider(),
  ),
  ProviderManifestEntry(
    descriptor: OpenRouterProvider().descriptor,
    factory: () => OpenRouterProvider(),
  ),
  ProviderManifestEntry(
    descriptor: DeepSeekProvider().descriptor,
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
