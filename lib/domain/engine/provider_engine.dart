import 'dart:async';

import 'package:token_watch/data/errors.dart';
import 'package:token_watch/domain/entities/activity_event.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/entities/settings_config.dart';
import 'package:token_watch/domain/repositories/provider_repository.dart';

import 'fetch_orchestrator.dart';
import 'provider_registry.dart';

/// Facade that coordinates provider discovery, refresh orchestration,
/// local caching, history recording, and activity logging.
class ProviderEngine {
  final ProviderRegistry registry;
  final FetchOrchestrator orchestrator;
  final ProviderRepository? _repository;
  SettingsConfig _settings;

  final _snapshotController =
      StreamController<Map<ProviderId, ProviderSnapshot>>.broadcast();
  final Map<ProviderId, ProviderSnapshot> _snapshot = {};
  final Map<ProviderId, ProviderSnapshot> _cache = {};

  ProviderEngine({
    required this.registry,
    required this.orchestrator,
    SettingsConfig? initialSettings,
    ProviderRepository? repository,
  })  : _settings = initialSettings ?? SettingsConfig.defaultConfig(),
        _repository = repository;

  /// Load cached snapshots from repository on initialization.
  Future<void> loadFromCache() async {
    final repo = _repository;
    if (repo == null) return;
    final cached = await repo.getAllCachedSnapshots();
    if (cached.isNotEmpty) {
      _cache.addAll(cached);
      _snapshot.addAll(cached);
      if (!_snapshotController.isClosed) {
        _snapshotController.add(Map.unmodifiable(_snapshot));
      }
    }
  }

  Future<ProviderSnapshot?> _lookupCache(ProviderId id) async {
    if (_cache.containsKey(id)) return _cache[id];
    return _repository?.getCachedSnapshot(id);
  }

  Future<Map<ProviderId, ProviderRefreshOutcome>> refreshAllWithOutcomes({
    List<ProviderId>? providerIds,
    Map<ProviderId, Map<String, String>>? credentialsByProvider,
    Map<ProviderId, String>? apiKeys,
  }) async {
    final outcomes = await orchestrator.refreshAllWithOutcomes(
      providerIds: providerIds,
      credentialsByProvider: credentialsByProvider,
      apiKeys: apiKeys,
      cacheLookup: _lookupCache,
    );

    for (final entry in outcomes.entries) {
      final id = entry.key;
      final outcome = entry.value;
      final snap = outcome.snapshot;
      if (snap != null && (snap.hasData || snap.statusMessage != null)) {
        _snapshot[id] = snap;
        _cache[id] = snap;
        if (!outcome.isFromCache) {
          await _repository?.saveSnapshot(snap);
          if (snap.hasData) {
            await _repository?.recordUsageHistory(snap);
          }
        }
      }
      await _recordRefreshActivity(id, outcome);
    }

    if (!_snapshotController.isClosed) {
      _snapshotController.add(Map.unmodifiable(_snapshot));
    }
    return outcomes;
  }

  Future<void> _recordRefreshActivity(
    ProviderId id,
    ProviderRefreshOutcome outcome,
  ) async {
    final repo = _repository;
    if (repo == null) return;
    final now = DateTime.now();
    final eventId = '${id.id}_${now.microsecondsSinceEpoch}';

    if (outcome.error != null) {
      final err = outcome.error!;
      final isAuth = err is AuthError || err is AuthorizationError;
      final msg = err is AppException ? err.displayMessage : err.toString();
      await repo.saveActivityEvent(
        ActivityEvent(
          id: eventId,
          providerId: id,
          type: isAuth
              ? ActivityEventType.authFailure
              : ActivityEventType.connectionFailure,
          message: msg,
          timestamp: now,
        ),
      );
    } else if (outcome.snapshot != null && !outcome.isFromCache) {
      await repo.saveActivityEvent(
        ActivityEvent(
          id: eventId,
          providerId: id,
          type: ActivityEventType.refreshSuccess,
          message: outcome.snapshot!.statusMessage ??
              'Synchronized ${id.displayName} usage data.',
          timestamp: now,
        ),
      );
    }
  }

  Future<Map<ProviderId, ProviderSnapshot>> refreshAll({
    List<ProviderId>? providerIds,
    Map<ProviderId, String>? apiKeys,
    Map<ProviderId, Map<String, String>>? credentialsByProvider,
  }) async {
    await refreshAllWithOutcomes(
      providerIds: providerIds,
      apiKeys: apiKeys,
      credentialsByProvider: credentialsByProvider,
    );
    return Map.unmodifiable(_snapshot);
  }

  Future<Map<ProviderId, ProviderSnapshot>> refreshProvider(
    ProviderId id, {
    Map<String, String>? credentials,
    Map<ProviderId, String>? apiKeys,
  }) async {
    final creds = credentials != null
        ? {id: credentials}
        : apiKeys != null
            ? {
                for (final e in apiKeys.entries) e.key: {'api_key': e.value},
              }
            : null;
    await refreshAllWithOutcomes(
      providerIds: [id],
      credentialsByProvider: creds,
    );
    return Map.unmodifiable(_snapshot);
  }

  ProviderSnapshot? getSnapshot(ProviderId id) => _snapshot[id];

  List<ProviderId> getEnabledProviders() {
    return _settings.enabledProviders.entries
        .where((e) => e.value)
        .map((e) => e.key)
        .toList();
  }

  void updateSettings(SettingsConfig config) {
    _settings = config;
    orchestrator.updateSettings(config);
  }

  Stream<Map<ProviderId, ProviderSnapshot>> get snapshotStream =>
      _snapshotController.stream;

  Future<void> persistSnapshot(ProviderId id, ProviderSnapshot snapshot) async {
    _cache[id] = snapshot;
    _snapshot[id] = snapshot;
    await _repository?.saveSnapshot(snapshot);
  }

  Future<List<ProviderSnapshot>> getUsageHistory({
    ProviderId? providerId,
    DateTime? from,
    DateTime? to,
  }) async {
    return await _repository?.getUsageHistory(
          providerId: providerId,
          from: from,
          to: to,
        ) ??
        [];
  }

  Future<List<ActivityEvent>> getActivityEvents({int limit = 50}) async {
    return await _repository?.getActivityEvents(limit: limit) ?? [];
  }

  Future<void> logActivityEvent(ActivityEvent event) async {
    await _repository?.saveActivityEvent(event);
  }

  Future<void> clearCache() async {
    _cache.clear();
    _snapshot.clear();
    await _repository?.clearCache();
    if (!_snapshotController.isClosed) {
      _snapshotController.add(const {});
    }
  }

  Future<void> clearUsageHistory() async {
    await _repository?.clearUsageHistory();
  }

  Future<void> pruneHistoryOlderThan(Duration retention) async {
    await _repository?.pruneHistoryOlderThan(retention);
  }

  Map<ProviderId, ProviderSnapshot> loadCachedSnapshots() => Map.from(_cache);

  void dispose() {
    _snapshotController.close();
  }
}
