import 'package:token_watch/domain/engine/provider_registry.dart';
import 'package:token_watch/providers/provider_manifest.dart';

/// Registers all providers declared in [kProviderManifest].
void registerAllProviders() {
  for (final entry in kProviderManifest) {
    ProviderRegistry.register(
      entry.descriptor.id,
      entry.descriptor,
      entry.factory,
    );
  }
}
