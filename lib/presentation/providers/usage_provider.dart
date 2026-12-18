import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:token_watch/data/datasources/local/notification_service.dart';
import 'package:token_watch/data/errors.dart';
import 'package:token_watch/domain/engine/fetch_orchestrator.dart';
import 'package:token_watch/domain/engine/provider_engine.dart';
import 'package:token_watch/domain/entities/activity_event.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/entities/settings_config.dart';
import 'package:token_watch/domain/repositories/settings_repository.dart';
import 'package:token_watch/domain/services/alert_service.dart';
import 'package:token_watch/presentation/providers/engine_provider.dart';
import 'package:token_watch/presentation/providers/settings_provider.dart';

enum RefreshState { idle, loading, error }

class ProviderUpdateEvent {
  final ProviderId providerId;
  final ProviderSnapshot? snapshot;
  final String? error;
  final DateTime timestamp;

  ProviderUpdateEvent({
    required this.providerId,
    this.snapshot,
    this.error,
    required this.timestamp,
  });
}

class UsageState {
  final Map<ProviderId, ProviderSnapshot> snapshots;
  final Map<ProviderId, String> errors;
  final Map<ProviderId, bool> isRefreshing;
  final List<UsageAlert> activeAlerts;
  final List<ActivityEvent> activityEvents;
  final RefreshState refreshState;
  final DateTime? lastFullRefresh;
  final DateTime? lastAttemptedRefresh;

  const UsageState({
    required this.snapshots,
    required this.errors,
    required this.isRefreshing,
    this.activeAlerts = const [],
    this.activityEvents = const [],
    required this.refreshState,
    this.lastFullRefresh,
    this.lastAttemptedRefresh,
  });

  factory UsageState.initial() {
    return const UsageState(
      snapshots: <ProviderId, ProviderSnapshot>{},
      errors: <ProviderId, String>{},
      isRefreshing: <ProviderId, bool>{},
      activeAlerts: [],
      activityEvents: [],
      refreshState: RefreshState.idle,
    );
  }

  UsageState copyWith({
    Map<ProviderId, ProviderSnapshot>? snapshots,
    Map<ProviderId, String>? errors,
    Map<ProviderId, bool>? isRefreshing,
    List<UsageAlert>? activeAlerts,
    List<ActivityEvent>? activityEvents,
    RefreshState? refreshState,
    DateTime? lastFullRefresh,
    DateTime? lastAttemptedRefresh,
  }) {
    return UsageState(
      snapshots: snapshots ?? this.snapshots,
      errors: errors ?? this.errors,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      activeAlerts: activeAlerts ?? this.activeAlerts,
      activityEvents: activityEvents ?? this.activityEvents,
      refreshState: refreshState ?? this.refreshState,
      lastFullRefresh: lastFullRefresh ?? this.lastFullRefresh,
      lastAttemptedRefresh: lastAttemptedRefresh ?? this.lastAttemptedRefresh,
    );
  }

  int get totalSessionUsed =>
      snapshots.values.fold(0, (sum, s) => sum + (s.sessionUsed ?? 0));
  int get totalSessionLimit =>
      snapshots.values.fold(0, (sum, s) => sum + (s.sessionLimit ?? 0));
  int get totalWeeklyUsed =>
      snapshots.values.fold(0, (sum, s) => sum + (s.weeklyUsed ?? 0));
  int get totalWeeklyLimit =>
      snapshots.values.fold(0, (sum, s) => sum + (s.weeklyLimit ?? 0));
  double get totalEstimatedCost =>
      snapshots.values.fold(0.0, (sum, s) => sum + (s.estimatedCost ?? 0.0));

  bool get hasData => snapshots.isNotEmpty;
  bool get hasErrors => errors.isNotEmpty;
}

final alertServiceProvider = Provider<AlertService>((ref) => AlertService());

final usageNotifierProvider = StateNotifierProvider<UsageNotifier, UsageState>((
  ref,
) {
  final engine = ref.watch(providerEngineProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final alertService = ref.watch(alertServiceProvider);
  final notifier = UsageNotifier(
    engine: engine,
    settingsRepository: settingsRepo,
    alertService: alertService,
    getSettings: () => ref.read(settingsNotifierProvider),
  );
  ref.listen<SettingsConfig>(settingsNotifierProvider, (_, next) {
    notifier.onSettingsChanged(next);
  });
  return notifier;
}, name: 'UsageNotifier');

final usageStateProvider = Provider<UsageState>((ref) {
  return ref.watch(usageNotifierProvider);
});

final providerUpdateStreamProvider = StreamProvider<ProviderUpdateEvent>((ref) {
  return ref.watch(usageNotifierProvider.notifier).eventStream;
});

final providerSnapshotsProvider = Provider<Map<ProviderId, ProviderSnapshot>>((
  ref,
) {
  return ref.watch(usageNotifierProvider).snapshots;
});

Provider<ProviderSnapshot?> singleProviderSnapshotProvider(
  ProviderId providerId,
) {
  return Provider<ProviderSnapshot?>((ref) {
    return ref.watch(usageNotifierProvider).snapshots[providerId];
  });
}

Provider<bool> isRefreshingProviderProvider(ProviderId providerId) {
  return Provider<bool>((ref) {
    return ref.watch(usageNotifierProvider).isRefreshing[providerId] ?? false;
  });
}

final totalEstimatedCostProvider = Provider<double>((ref) {
  return ref.watch(usageNotifierProvider).totalEstimatedCost;
});

class UsageNotifier extends StateNotifier<UsageState> {
  final ProviderEngine _engine;
  final SettingsRepository _settingsRepository;
  final AlertService _alertService;
  final SettingsConfig Function() _getSettings;
  final StreamController<ProviderUpdateEvent> _eventController =
      StreamController<ProviderUpdateEvent>.broadcast();

  Timer? _autoRefreshTimer;

  UsageNotifier({
    required ProviderEngine engine,
    required SettingsRepository settingsRepository,
    required AlertService alertService,
    required SettingsConfig Function() getSettings,
  })  : _engine = engine,
        _settingsRepository = settingsRepository,
        _alertService = alertService,
        _getSettings = getSettings,
        super(UsageState.initial()) {
    _init();
  }

  Future<void> _init() async {
    await _engine.loadFromCache();
    final cached = _engine.loadCachedSnapshots();
    final events = await _engine.getActivityEvents(limit: 30);

    DateTime? latestSync;
    for (final s in cached.values) {
      if (s.fetchedAt != null &&
          (latestSync == null || s.fetchedAt!.isAfter(latestSync))) {
        latestSync = s.fetchedAt;
      }
    }

    if (mounted) {
      state = state.copyWith(
        snapshots: cached,
        activityEvents: events,
        lastFullRefresh: latestSync,
      );
    }

    _scheduleAutoRefresh(_getSettings());

    // Trigger initial refresh only if credentials exist and cache is empty
    try {
      final creds = await _settingsRepository.getAllCredentials();
      if (!mounted) return;
      if (creds.isNotEmpty && cached.isEmpty) {
        await refreshAll();
      }
    } catch (_) {
      // Keep cached state if secure storage read fails
    }
  }

  void onSettingsChanged(SettingsConfig settings) {
    _scheduleAutoRefresh(settings);
  }

  void _scheduleAutoRefresh(SettingsConfig settings) {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
    if (!settings.autoRefreshEnabled) return;
    _autoRefreshTimer = Timer.periodic(settings.refreshInterval, (_) {
      refreshAll();
    });
  }

  Stream<ProviderUpdateEvent> get eventStream => _eventController.stream;

  String _formatError(Object error) {
    if (error is AppException) return error.displayMessage;
    return error.toString();
  }

  Future<void> refreshProvider(ProviderId id) async {
    final Map<String, String> creds;
    try {
      creds = await _settingsRepository.getAllCredentialsForProvider(id);
    } catch (e) {
      if (!mounted) return;
      final nextErrors = Map<ProviderId, String>.from(state.errors)
        ..[id] = _formatError(e);
      state =
          state.copyWith(errors: nextErrors, refreshState: RefreshState.error);
      return;
    }
    if (!mounted) return;
    final nextRefreshing = Map<ProviderId, bool>.from(state.isRefreshing)
      ..[id] = true;
    final nextErrors = Map<ProviderId, String>.from(state.errors)..remove(id);

    state = state.copyWith(
      isRefreshing: nextRefreshing,
      errors: nextErrors,
      refreshState: RefreshState.loading,
      lastAttemptedRefresh: DateTime.now(),
    );

    try {
      final outcomes = await _engine.refreshAllWithOutcomes(
        providerIds: [id],
        credentialsByProvider: {id: creds},
      );
      if (!mounted) return;
      await _applyOutcomes(outcomes);
    } finally {
      if (mounted) {
        final refreshed = Map<ProviderId, bool>.from(state.isRefreshing)
          ..[id] = false;
        state = state.copyWith(
          isRefreshing: refreshed,
          refreshState:
              state.errors.isNotEmpty ? RefreshState.error : RefreshState.idle,
        );
      }
    }
  }

  Future<void> refreshAll() async {
    final Map<ProviderId, Map<String, String>> allCreds;
    try {
      allCreds = await _settingsRepository.getAllCredentials();
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(
        refreshState: RefreshState.error,
        lastAttemptedRefresh: DateTime.now(),
      );
      return;
    }
    if (!mounted) return;

    final targetIds = _engine
        .getEnabledProviders()
        .where((id) => allCreds.containsKey(id))
        .toList();

    if (targetIds.isEmpty) {
      state = state.copyWith(
        refreshState: RefreshState.idle,
        lastAttemptedRefresh: DateTime.now(),
      );
      return;
    }

    final refreshingMap = Map<ProviderId, bool>.from(state.isRefreshing);
    for (final id in targetIds) {
      refreshingMap[id] = true;
    }

    state = state.copyWith(
      isRefreshing: refreshingMap,
      refreshState: RefreshState.loading,
      lastAttemptedRefresh: DateTime.now(),
    );

    try {
      final outcomes = await _engine.refreshAllWithOutcomes(
        providerIds: targetIds,
        credentialsByProvider: allCreds,
      );
      if (!mounted) return;
      await _applyOutcomes(outcomes);
    } finally {
      if (mounted) {
        final doneMap = Map<ProviderId, bool>.from(state.isRefreshing);
        for (final id in targetIds) {
          doneMap[id] = false;
        }
        state = state.copyWith(
          isRefreshing: doneMap,
          refreshState:
              state.errors.isNotEmpty ? RefreshState.error : RefreshState.idle,
        );
      }
    }
  }

  Future<void> _applyOutcomes(
    Map<ProviderId, ProviderRefreshOutcome> outcomes,
  ) async {
    final updatedSnapshots = Map<ProviderId, ProviderSnapshot>.from(
      state.snapshots,
    );
    final updatedErrors = Map<ProviderId, String>.from(state.errors);
    bool anyLiveSuccess = false;

    for (final entry in outcomes.entries) {
      final id = entry.key;
      final outcome = entry.value;

      if (outcome.snapshot != null &&
          (outcome.snapshot!.hasData ||
              outcome.snapshot!.statusMessage != null)) {
        updatedSnapshots[id] = outcome.snapshot!;
      }

      if (outcome.error != null) {
        final msg = _formatError(outcome.error!);
        updatedErrors[id] = msg;
        if (!_eventController.isClosed) {
          _eventController.add(
            ProviderUpdateEvent(
              providerId: id,
              snapshot: outcome.snapshot,
              error: msg,
              timestamp: DateTime.now(),
            ),
          );
        }
      } else {
        updatedErrors.remove(id);
        if (!outcome.isFromCache) anyLiveSuccess = true;
        if (!_eventController.isClosed) {
          _eventController.add(
            ProviderUpdateEvent(
              providerId: id,
              snapshot: outcome.snapshot,
              timestamp: DateTime.now(),
            ),
          );
        }
      }
    }

    final settings = _getSettings();
    final alerts = _alertService.evaluate(
      snapshots: updatedSnapshots,
      errors: updatedErrors,
      settings: settings,
    );

    for (final alert in alerts) {
      await NotificationService.showAlert(alert);
      await _engine.logActivityEvent(
        ActivityEvent(
          id: '${alert.providerId.id}_alert_${alert.triggeredAt.microsecondsSinceEpoch}',
          providerId: alert.providerId,
          type: alert.type,
          message: alert.message,
          timestamp: alert.triggeredAt,
        ),
      );
    }

    final events = await _engine.getActivityEvents(limit: 30);
    if (!mounted) return;

    state = state.copyWith(
      snapshots: updatedSnapshots,
      errors: updatedErrors,
      activeAlerts: alerts.isNotEmpty
          ? alerts
          : state.activeAlerts
              .where((a) => updatedErrors.containsKey(a.providerId))
              .toList(),
      activityEvents: events,
      lastFullRefresh: anyLiveSuccess ? DateTime.now() : state.lastFullRefresh,
    );
  }

  void dismissAlert(int index) {
    if (index < 0 || index >= state.activeAlerts.length) return;
    final next = List<UsageAlert>.from(state.activeAlerts)..removeAt(index);
    state = state.copyWith(activeAlerts: next);
  }

  Future<void> reloadActivity() async {
    final events = await _engine.getActivityEvents(limit: 30);
    if (!mounted) return;
    state = state.copyWith(activityEvents: events);
  }

  Future<void> clearCache() async {
    await _engine.clearCache();
    if (!mounted) return;
    state = UsageState.initial().copyWith(activityEvents: state.activityEvents);
  }

  Future<void> clearUsageHistory() async {
    await _engine.clearUsageHistory();
    if (!mounted) return;
    state = state.copyWith(activityEvents: const []);
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _eventController.close();
    super.dispose();
  }
}
