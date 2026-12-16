import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:token_watch/domain/engine/provider_engine.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/settings_config.dart';
import 'package:token_watch/domain/repositories/settings_repository.dart';
import 'package:token_watch/presentation/providers/engine_provider.dart';

final settingsConfigProvider = Provider<SettingsConfig>((ref) {
  return ref.watch(settingsNotifierProvider);
});

final settingsNotifierProvider =
    StateNotifierProvider<SettingsNotifier, SettingsConfig>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  final engine = ref.watch(providerEngineProvider);
  return SettingsNotifier(repository: repo, engine: engine);
});

/// Derived provider that only emits the current themeMode — avoids
/// full MaterialApp rebuilds when unrelated settings change.
final themeModeProvider = Provider<ThemeMode>((ref) {
  return ref.watch(settingsNotifierProvider.select((s) => s.themeMode));
});

class SettingsNotifier extends StateNotifier<SettingsConfig> {
  final SettingsRepository? _repository;
  final ProviderEngine? _engine;
  bool _loaded = false;

  SettingsNotifier({SettingsRepository? repository, ProviderEngine? engine})
      : _repository = repository,
        _engine = engine,
        super(SettingsConfig.defaultConfig()) {
    _load();
  }

  bool get isLoaded => _loaded;

  Future<void> _load() async {
    final repo = _repository;
    if (repo == null) {
      _loaded = true;
      return;
    }
    try {
      final loaded = await repo.getSettings();
      if (!mounted) return;
      state = loaded;
      _engine?.updateSettings(loaded);
    } catch (_) {
      // Keep defaults on read failure
    } finally {
      _loaded = true;
    }
  }

  Future<void> _updateAndPersist(SettingsConfig next) async {
    if (!mounted) return;
    state = next;
    _engine?.updateSettings(next);
    await _repository?.saveSettings(next);
  }

  Future<void> toggleProvider(ProviderId id, bool enabled) async {
    final current = Map<ProviderId, bool>.from(state.enabledProviders);
    current[id] = enabled;
    await _updateAndPersist(state.copyWith(enabledProviders: current));
  }

  Future<void> toggleProviderAlert(ProviderId id, bool enabled) async {
    final current = Map<ProviderId, bool>.from(state.perProviderAlerts);
    current[id] = enabled;
    await _updateAndPersist(state.copyWith(perProviderAlerts: current));
  }

  Future<void> setMonthlyBudget(ProviderId id, double? budgetUsd) async {
    final current = Map<ProviderId, double>.from(state.monthlyBudgetsUsd);
    if (budgetUsd == null || budgetUsd <= 0) {
      current.remove(id);
    } else {
      current[id] = budgetUsd;
    }
    await _updateAndPersist(state.copyWith(monthlyBudgetsUsd: current));
  }

  Future<void> setQuotaThresholdPercent(ProviderId id, double? percent) async {
    final current = Map<ProviderId, double>.from(state.quotaThresholdsPercent);
    if (percent == null || percent <= 0) {
      current.remove(id);
    } else {
      current[id] = percent.clamp(1, 100);
    }
    await _updateAndPersist(state.copyWith(quotaThresholdsPercent: current));
  }

  Future<void> setPreferredCurrency(String currency) async {
    await _updateAndPersist(
      state.copyWith(preferredCurrency: currency.toUpperCase()),
    );
  }

  Future<void> setRefreshInterval(Duration interval) async {
    await _updateAndPersist(state.copyWith(refreshInterval: interval));
  }

  Future<void> setTtl(Duration ttl) async {
    await _updateAndPersist(state.copyWith(ttl: ttl));
  }

  Future<void> setAutoRefresh(bool enabled) async {
    await _updateAndPersist(state.copyWith(autoRefreshEnabled: enabled));
  }

  Future<void> setNotifications(bool enabled) async {
    await _updateAndPersist(state.copyWith(notificationsEnabled: enabled));
  }

  Future<void> setAlertThreshold(double threshold) async {
    await _updateAndPersist(state.copyWith(alertThreshold: threshold));
  }

  Future<void> setRetentionDays(int days) async {
    await _updateAndPersist(state.copyWith(retentionDays: days));
    await _engine?.pruneHistoryOlderThan(Duration(days: days));
  }

  Future<void> setHasCompletedOnboarding(bool completed) async {
    await _updateAndPersist(state.copyWith(hasCompletedOnboarding: completed));
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _updateAndPersist(state.copyWith(themeMode: mode));
  }

  String exportSettingsJson() {
    return const JsonEncoder.withIndent('  ').convert(state.toJson());
  }

  Future<void> importSettingsJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map) {
      throw const FormatException('Invalid settings JSON');
    }
    final config = SettingsConfig.fromJson(Map<String, dynamic>.from(decoded));
    await _updateAndPersist(config);
  }
}
