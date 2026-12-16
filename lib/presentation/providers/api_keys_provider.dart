import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:token_watch/data/datasources/local/secure_storage_datasource.dart';
import 'package:token_watch/data/errors.dart';
import 'package:token_watch/domain/engine/provider_registry.dart';
import 'package:token_watch/domain/entities/activity_event.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/repositories/settings_repository.dart';
import 'package:token_watch/presentation/providers/engine_provider.dart';
import 'package:token_watch/providers/base_provider.dart';

/// State for configured provider credentials.
/// Stores masked previews for UI display rather than holding all raw keys in widget state.
class ApiKeysState {
  final Set<ProviderId> configuredProviders;
  final Map<ProviderId, String> maskedKeys;
  final Map<ProviderId, bool> saving;
  final Map<ProviderId, bool> testing;

  const ApiKeysState({
    this.configuredProviders = const {},
    this.maskedKeys = const {},
    this.saving = const {},
    this.testing = const {},
  });

  factory ApiKeysState.initial() => const ApiKeysState();

  ApiKeysState copyWith({
    Set<ProviderId>? configuredProviders,
    Map<ProviderId, String>? maskedKeys,
    Map<ProviderId, bool>? saving,
    Map<ProviderId, bool>? testing,
  }) {
    return ApiKeysState(
      configuredProviders: configuredProviders ?? this.configuredProviders,
      maskedKeys: maskedKeys ?? this.maskedKeys,
      saving: saving ?? this.saving,
      testing: testing ?? this.testing,
    );
  }

  bool isConfigured(ProviderId id) => configuredProviders.contains(id);
  String? maskedKeyFor(ProviderId id) => maskedKeys[id];
  bool isSaving(ProviderId id) => saving[id] ?? false;
  bool isTesting(ProviderId id) => testing[id] ?? false;
}

final apiKeysNotifierProvider =
    StateNotifierProvider<ApiKeysNotifier, ApiKeysState>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  final registry = ref.watch(providerRegistryProvider);
  final engine = ref.watch(providerEngineProvider);
  return ApiKeysNotifier(
    repository: repo,
    registry: registry,
    onCredentialEvent: engine.logActivityEvent,
  );
});

class ApiKeysNotifier extends StateNotifier<ApiKeysState> {
  final SettingsRepository _repository;
  final ProviderRegistry _registry;
  final Future<void> Function(ActivityEvent)? _onCredentialEvent;

  ApiKeysNotifier({
    required SettingsRepository repository,
    required ProviderRegistry registry,
    Future<void> Function(ActivityEvent)? onCredentialEvent,
  })  : _repository = repository,
        _registry = registry,
        _onCredentialEvent = onCredentialEvent,
        super(ApiKeysState.initial()) {
    refreshConfiguredStatus();
  }

  Future<void> refreshConfiguredStatus() async {
    try {
      final allCreds = await _repository.getAllCredentials();
      final configured = <ProviderId>{};
      final masked = <ProviderId, String>{};
      for (final entry in allCreds.entries) {
        final apiKey = entry.value['api_key'] ?? '';
        if (apiKey.isNotEmpty) {
          configured.add(entry.key);
          masked[entry.key] = SecureStorageDatasource.maskSecret(apiKey);
        }
      }
      if (!mounted) return;
      state = state.copyWith(
        configuredProviders: configured,
        maskedKeys: masked,
      );
    } catch (_) {}
  }

  Future<Map<String, String>> loadCredentialsForProvider(ProviderId id) async {
    try {
      return await _repository.getAllCredentialsForProvider(id);
    } catch (_) {
      return {};
    }
  }

  Future<CredentialValidationResult> validateCredentials(
    ProviderId id,
    Map<String, String> credentials,
  ) async {
    final nextTesting = Map<ProviderId, bool>.from(state.testing)..[id] = true;
    state = state.copyWith(testing: nextTesting);

    try {
      final adapter = _registry.create(id);
      if (adapter == null) {
        return CredentialValidationResult(
          isValid: false,
          message: 'Provider ${id.displayName} is not registered.',
          hasUsagePermissions: false,
        );
      }
      return await adapter.validateCredentials(credentials);
    } on AppException catch (e) {
      return CredentialValidationResult(
        isValid: false,
        message: e.displayMessage,
        hasUsagePermissions: false,
      );
    } catch (e) {
      return CredentialValidationResult(
        isValid: false,
        message: 'Connection test failed: ${e.toString()}',
        hasUsagePermissions: false,
      );
    } finally {
      if (mounted) {
        final doneTesting = Map<ProviderId, bool>.from(state.testing)
          ..[id] = false;
        state = state.copyWith(testing: doneTesting);
      }
    }
  }

  Future<void> saveCredentials(
    ProviderId id,
    Map<String, String> credentials,
  ) async {
    final nextSaving = Map<ProviderId, bool>.from(state.saving)..[id] = true;
    state = state.copyWith(saving: nextSaving);

    try {
      for (final entry in credentials.entries) {
        final val = entry.value.trim();
        await _repository.setCredential(id, val, field: entry.key);
      }
      await refreshConfiguredStatus();
      await _onCredentialEvent?.call(
        ActivityEvent(
          id: '${id.id}_cred_${DateTime.now().microsecondsSinceEpoch}',
          providerId: id,
          type: ActivityEventType.credentialUpdated,
          message: 'Updated ${id.displayName} credentials securely.',
          timestamp: DateTime.now(),
        ),
      );
    } finally {
      if (mounted) {
        final doneSaving = Map<ProviderId, bool>.from(state.saving)
          ..[id] = false;
        state = state.copyWith(saving: doneSaving);
      }
    }
  }

  Future<void> deleteCredentials(ProviderId id) async {
    final nextSaving = Map<ProviderId, bool>.from(state.saving)..[id] = true;
    state = state.copyWith(saving: nextSaving);

    try {
      await _repository.deleteCredentials(id);
      await refreshConfiguredStatus();
      await _onCredentialEvent?.call(
        ActivityEvent(
          id: '${id.id}_del_${DateTime.now().microsecondsSinceEpoch}',
          providerId: id,
          type: ActivityEventType.credentialUpdated,
          message: 'Removed ${id.displayName} credentials.',
          timestamp: DateTime.now(),
        ),
      );
    } finally {
      if (mounted) {
        final doneSaving = Map<ProviderId, bool>.from(state.saving)
          ..[id] = false;
        state = state.copyWith(saving: doneSaving);
      }
    }
  }
}
