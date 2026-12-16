import 'dart:async';

import 'package:token_watch/data/errors.dart';
import '../entities/data_freshness.dart';
import '../entities/fetch_context.dart';
import '../entities/provider_id.dart';
import '../entities/provider_snapshot.dart';
import '../entities/settings_config.dart';
import '../strategies/api_strategy.dart';
import '../strategies/fallback_strategy.dart';
import 'fetch_pipeline.dart';
import 'provider_registry.dart';

class ProviderRefreshOutcome {
  final ProviderId providerId;
  final ProviderSnapshot? snapshot;
  final Object? error;
  final bool isFromCache;

  const ProviderRefreshOutcome({
    required this.providerId,
    this.snapshot,
    this.error,
    this.isFromCache = false,
  });

  bool get isSuccess => snapshot != null && error == null;
}

class FetchOrchestrator {
  final ProviderRegistry registry;
  SettingsConfig _settings;
  DateTime? _lastRefresh;
  DateTime? _lastAttempt;
  final Map<ProviderId, Future<ProviderRefreshOutcome>> _inFlight = {};

  FetchOrchestrator({required this.registry, SettingsConfig? settings})
      : _settings = settings ?? SettingsConfig.defaultConfig();

  void updateSettings(SettingsConfig settings) {
    _settings = settings;
  }

  Future<ProviderRefreshOutcome> refreshProviderWithOutcome(
    ProviderId id, {
    Map<String, String> credentials = const {},
    CachedSnapshotLookup? cacheLookup,
    bool force = false,
  }) {
    final existing = _inFlight[id];
    if (existing != null && !force) {
      return existing;
    }

    final future = _executeSingle(
      id,
      credentials: credentials,
      cacheLookup: cacheLookup,
    ).whenComplete(() {
      _inFlight.remove(id);
    });

    _inFlight[id] = future;
    return future;
  }

  Future<ProviderRefreshOutcome> _executeSingle(
    ProviderId id, {
    required Map<String, String> credentials,
    CachedSnapshotLookup? cacheLookup,
  }) async {
    final adapter = registry.create(id);
    if (adapter == null) {
      return ProviderRefreshOutcome(
        providerId: id,
        error: ConfigurationError(
          'Provider ${id.displayName} is not registered',
        ),
      );
    }

    final context = FetchContext(
      providerId: id,
      sourceMode: adapter.defaultSource,
      credentials: credentials,
    );

    final pipeline = FetchPipeline(
      strategies: [
        ApiStrategy(fetcher: adapter.fetch),
        FallbackStrategy(cacheLookup: cacheLookup, ttl: _settings.ttl),
      ],
    );

    final result = await pipeline.execute(context);
    if (result.isSuccess && result.snapshot != null) {
      final usedFallback = result.attempts.isNotEmpty &&
          result.attempts.last.strategyId == 'fallback';
      Object? apiError;
      if (usedFallback) {
        final failedAttempt = result.attempts
            .where((a) => a.status == FetchAttemptStatus.failed)
            .toList();
        if (failedAttempt.isNotEmpty) {
          apiError = failedAttempt.first.error;
        }
      }
      return ProviderRefreshOutcome(
        providerId: id,
        snapshot: result.snapshot,
        error: apiError,
        isFromCache: usedFallback,
      );
    }

    // Extract the primary API error if available
    Object? primaryError = result.error;
    for (final attempt in result.attempts) {
      if (attempt.status == FetchAttemptStatus.failed &&
          attempt.error != null) {
        primaryError = attempt.error;
        break;
      }
    }

    return ProviderRefreshOutcome(
      providerId: id,
      snapshot: ProviderSnapshot(
        providerId: id,
        fetchedAt: DateTime.now(),
        freshness: DataFreshness.unavailable,
      ),
      error: primaryError,
    );
  }

  Future<Map<ProviderId, ProviderRefreshOutcome>> refreshAllWithOutcomes({
    List<ProviderId>? providerIds,
    Map<ProviderId, Map<String, String>>? credentialsByProvider,
    Map<ProviderId, String>? apiKeys,
    CachedSnapshotLookup? cacheLookup,
  }) async {
    _lastAttempt = DateTime.now();
    final ids = providerIds ?? ProviderId.values;

    final futures = ids.map((id) async {
      final creds = <String, String>{};
      if (credentialsByProvider != null && credentialsByProvider[id] != null) {
        creds.addAll(credentialsByProvider[id]!);
      } else {
        final key = apiKeys?[id];
        if (key != null && key.isNotEmpty) {
          creds['api_key'] = key;
        }
      }
      final outcome = await refreshProviderWithOutcome(
        id,
        credentials: creds,
        cacheLookup: cacheLookup,
      );
      return MapEntry(id, outcome);
    }).toList();

    final results = await Future.wait(futures);
    final map = <ProviderId, ProviderRefreshOutcome>{};
    bool anyLiveSuccess = false;
    for (final entry in results) {
      map[entry.key] = entry.value;
      if (entry.value.isSuccess && !entry.value.isFromCache) {
        anyLiveSuccess = true;
      }
    }
    if (anyLiveSuccess) {
      _lastRefresh = DateTime.now();
    }
    return map;
  }

  /// Backward-compatible refreshAll returning snapshots map.
  Future<Map<ProviderId, ProviderSnapshot>> refreshAll({
    List<ProviderId>? providerIds,
    Map<ProviderId, String>? apiKeys,
    Map<ProviderId, Map<String, String>>? credentialsByProvider,
  }) async {
    final outcomes = await refreshAllWithOutcomes(
      providerIds: providerIds,
      apiKeys: apiKeys,
      credentialsByProvider: credentialsByProvider,
    );
    return {
      for (final e in outcomes.entries)
        e.key: e.value.snapshot ?? ProviderSnapshot.empty(e.key),
    };
  }

  bool shouldRefresh(DateTime? lastRefresh) {
    final ttl = _settings.refreshInterval;
    if (lastRefresh == null) return true;
    return DateTime.now().difference(lastRefresh) > ttl;
  }

  DateTime? get lastRefresh => _lastRefresh;
  DateTime? get lastAttempt => _lastAttempt;
}
