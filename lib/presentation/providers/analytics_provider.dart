import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:token_watch/domain/engine/provider_engine.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/entities/settings_config.dart';
import 'package:token_watch/domain/services/analytics_service.dart';
import 'package:token_watch/presentation/providers/engine_provider.dart';
import 'package:token_watch/presentation/providers/settings_provider.dart';
import 'package:token_watch/presentation/providers/usage_provider.dart';

enum AnalyticsPeriod {
  today('Today'),
  sevenDays('7D'),
  thirtyDays('30D'),
  ninetyDays('90D'),
  custom('Custom');

  final String label;
  const AnalyticsPeriod(this.label);
}

class AnalyticsState {
  final AnalyticsPeriod selectedPeriod;
  final DateTimeRange dateRange;
  final AnalyticsSummary summary;
  final bool isLoading;

  const AnalyticsState({
    required this.selectedPeriod,
    required this.dateRange,
    required this.summary,
    this.isLoading = false,
  });

  factory AnalyticsState.initial() {
    final now = DateTime.now();
    return AnalyticsState(
      selectedPeriod: AnalyticsPeriod.sevenDays,
      dateRange: DateTimeRange(
        start: DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(const Duration(days: 6)),
        end: now,
      ),
      summary: const AnalyticsSummary(),
    );
  }

  AnalyticsState copyWith({
    AnalyticsPeriod? selectedPeriod,
    DateTimeRange? dateRange,
    AnalyticsSummary? summary,
    bool? isLoading,
  }) {
    return AnalyticsState(
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
      dateRange: dateRange ?? this.dateRange,
      summary: summary ?? this.summary,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

final analyticsServiceProvider = Provider<AnalyticsService>(
  (ref) => AnalyticsService(),
);

final analyticsNotifierProvider =
    StateNotifierProvider<AnalyticsNotifier, AnalyticsState>((ref) {
  final engine = ref.watch(providerEngineProvider);
  final service = ref.watch(analyticsServiceProvider);
  final notifier = AnalyticsNotifier(
    engine: engine,
    service: service,
    getSnapshots: () => ref.read(usageNotifierProvider).snapshots,
    getEnabledMap: () => ref.read(settingsNotifierProvider).enabledProviders,
  );
  ref.listen<UsageState>(usageNotifierProvider, (_, __) {
    notifier.recompute();
  });
  ref.listen<SettingsConfig>(settingsNotifierProvider, (prev, next) {
    if (prev?.enabledProviders != next.enabledProviders) {
      notifier.recompute();
    }
  });
  return notifier;
});

class AnalyticsNotifier extends StateNotifier<AnalyticsState> {
  final ProviderEngine _engine;
  final AnalyticsService _service;
  final Map<ProviderId, ProviderSnapshot> Function() _getSnapshots;
  final Map<ProviderId, bool> Function() _getEnabledMap;

  AnalyticsNotifier({
    required ProviderEngine engine,
    required AnalyticsService service,
    required Map<ProviderId, ProviderSnapshot> Function() getSnapshots,
    required Map<ProviderId, bool> Function() getEnabledMap,
  })  : _engine = engine,
        _service = service,
        _getSnapshots = getSnapshots,
        _getEnabledMap = getEnabledMap,
        super(AnalyticsState.initial()) {
    recompute();
  }

  Future<void> setPeriod(
    AnalyticsPeriod period, {
    DateTimeRange? customRange,
  }) async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final range = switch (period) {
      AnalyticsPeriod.today => DateTimeRange(start: todayStart, end: now),
      AnalyticsPeriod.sevenDays => DateTimeRange(
          start: todayStart.subtract(const Duration(days: 6)),
          end: now,
        ),
      AnalyticsPeriod.thirtyDays => DateTimeRange(
          start: todayStart.subtract(const Duration(days: 29)),
          end: now,
        ),
      AnalyticsPeriod.ninetyDays => DateTimeRange(
          start: todayStart.subtract(const Duration(days: 89)),
          end: now,
        ),
      AnalyticsPeriod.custom => customRange != null
          ? DateTimeRange(
              start: DateTime(
                customRange.start.year,
                customRange.start.month,
                customRange.start.day,
              ),
              end: DateTime(
                customRange.end.year,
                customRange.end.month,
                customRange.end.day,
                23,
                59,
                59,
                999,
              ),
            )
          : state.dateRange,
    };

    state = state.copyWith(selectedPeriod: period, dateRange: range);
    await recompute();
  }

  Future<void> recompute() async {
    state = state.copyWith(isLoading: true);
    try {
      final enabled = _getEnabledMap();
      final snapshots = _getSnapshots();
      final rawHistory = await _engine.getUsageHistory();
      if (!mounted) return;
      final filteredHistory =
          rawHistory.where((s) => enabled[s.providerId] ?? true).toList();

      final current = Map<ProviderId, ProviderSnapshot>.fromEntries(
        snapshots.entries.where((e) => enabled[e.key] ?? true),
      );

      final summary = _service.computeSummary(
        history: filteredHistory,
        currentSnapshots: current,
        from: state.dateRange.start,
        to: state.dateRange.end,
      );

      if (mounted) {
        state = state.copyWith(summary: summary, isLoading: false);
      }
    } catch (_) {
      if (mounted) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  Future<String> exportCsv() async {
    final history = await _engine.getUsageHistory(
      from: state.dateRange.start,
      to: state.dateRange.end,
    );
    return _service.exportCsv(history);
  }

  Future<String> exportJson() async {
    final history = await _engine.getUsageHistory(
      from: state.dateRange.start,
      to: state.dateRange.end,
    );
    return _service.exportJson(history);
  }
}
