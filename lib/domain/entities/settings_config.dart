import 'package:material_ui/material_ui.dart';
import 'provider_id.dart';

/// Immutable domain settings for the Token Watch application.
@immutable
class SettingsConfig {
  final Map<ProviderId, bool> enabledProviders;
  final Map<ProviderId, bool> perProviderAlerts;
  final Map<ProviderId, double> monthlyBudgetsUsd;
  final Map<ProviderId, double> quotaThresholdsPercent;
  final String preferredCurrency;
  final Duration refreshInterval;
  final Duration ttl;
  final bool autoRefreshEnabled;
  final bool notificationsEnabled;
  final double alertThreshold; // 0.0 - 1.0
  final int retentionDays;
  final bool hasCompletedOnboarding;
  final ThemeMode themeMode;

  const SettingsConfig({
    required this.enabledProviders,
    this.perProviderAlerts = const {},
    this.monthlyBudgetsUsd = const {},
    this.quotaThresholdsPercent = const {},
    this.preferredCurrency = 'USD',
    required this.refreshInterval,
    required this.ttl,
    this.autoRefreshEnabled = true,
    required this.notificationsEnabled,
    required this.alertThreshold,
    this.retentionDays = 90,
    this.hasCompletedOnboarding = false,
    required this.themeMode,
  });

  factory SettingsConfig.defaultConfig() {
    final enabled = <ProviderId, bool>{
      for (final p in ProviderId.values) p: true,
    };
    final alerts = <ProviderId, bool>{
      for (final p in ProviderId.values) p: true,
    };
    return SettingsConfig(
      enabledProviders: enabled,
      perProviderAlerts: alerts,
      monthlyBudgetsUsd: const {},
      quotaThresholdsPercent: const {},
      preferredCurrency: 'USD',
      refreshInterval: const Duration(minutes: 5),
      ttl: const Duration(minutes: 5),
      autoRefreshEnabled: true,
      notificationsEnabled: false,
      alertThreshold: 0.85,
      retentionDays: 90,
      hasCompletedOnboarding: false,
      themeMode: ThemeMode.system,
    );
  }

  bool isProviderEnabled(ProviderId id) => enabledProviders[id] ?? true;
  bool isAlertEnabledFor(ProviderId id) =>
      notificationsEnabled && (perProviderAlerts[id] ?? true);
  double? monthlyBudgetFor(ProviderId id) {
    final b = monthlyBudgetsUsd[id];
    return (b != null && b > 0) ? b : null;
  }

  double? quotaThresholdPercentFor(ProviderId id) {
    final pct = quotaThresholdsPercent[id];
    return (pct != null && pct > 0) ? pct : null;
  }

  SettingsConfig copyWith({
    Map<ProviderId, bool>? enabledProviders,
    Map<ProviderId, bool>? perProviderAlerts,
    Map<ProviderId, double>? monthlyBudgetsUsd,
    Map<ProviderId, double>? quotaThresholdsPercent,
    String? preferredCurrency,
    Duration? refreshInterval,
    Duration? ttl,
    bool? autoRefreshEnabled,
    bool? notificationsEnabled,
    double? alertThreshold,
    int? retentionDays,
    bool? hasCompletedOnboarding,
    ThemeMode? themeMode,
  }) {
    return SettingsConfig(
      enabledProviders: enabledProviders ?? this.enabledProviders,
      perProviderAlerts: perProviderAlerts ?? this.perProviderAlerts,
      monthlyBudgetsUsd: monthlyBudgetsUsd ?? this.monthlyBudgetsUsd,
      quotaThresholdsPercent:
          quotaThresholdsPercent ?? this.quotaThresholdsPercent,
      preferredCurrency: preferredCurrency ?? this.preferredCurrency,
      refreshInterval: refreshInterval ?? this.refreshInterval,
      ttl: ttl ?? this.ttl,
      autoRefreshEnabled: autoRefreshEnabled ?? this.autoRefreshEnabled,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      alertThreshold: alertThreshold ?? this.alertThreshold,
      retentionDays: retentionDays ?? this.retentionDays,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabledProviders': enabledProviders.map((k, v) => MapEntry(k.id, v)),
        'perProviderAlerts': perProviderAlerts.map((k, v) => MapEntry(k.id, v)),
        'monthlyBudgetsUsd': monthlyBudgetsUsd.map((k, v) => MapEntry(k.id, v)),
        'quotaThresholdsPercent':
            quotaThresholdsPercent.map((k, v) => MapEntry(k.id, v)),
        'preferredCurrency': preferredCurrency,
        'refreshIntervalMinutes': refreshInterval.inMinutes,
        'ttlMinutes': ttl.inMinutes,
        'autoRefreshEnabled': autoRefreshEnabled,
        'notificationsEnabled': notificationsEnabled,
        'alertThreshold': alertThreshold,
        'retentionDays': retentionDays,
        'hasCompletedOnboarding': hasCompletedOnboarding,
        'themeModeIndex': themeMode.index,
      };

  factory SettingsConfig.fromJson(Map<String, dynamic> json) {
    final enabled = <ProviderId, bool>{
      for (final p in ProviderId.values) p: true,
    };
    final rawEnabled = json['enabledProviders'];
    if (rawEnabled is Map) {
      for (final e in rawEnabled.entries) {
        final match = ProviderId.values.where((p) => p.id == e.key);
        if (match.isNotEmpty && e.value is bool) {
          enabled[match.first] = e.value as bool;
        }
      }
    }

    final alerts = <ProviderId, bool>{
      for (final p in ProviderId.values) p: true,
    };
    final rawAlerts = json['perProviderAlerts'];
    if (rawAlerts is Map) {
      for (final e in rawAlerts.entries) {
        final match = ProviderId.values.where((p) => p.id == e.key);
        if (match.isNotEmpty && e.value is bool) {
          alerts[match.first] = e.value as bool;
        }
      }
    }

    final budgets = <ProviderId, double>{};
    final rawBudgets = json['monthlyBudgetsUsd'];
    if (rawBudgets is Map) {
      for (final e in rawBudgets.entries) {
        final match = ProviderId.values.where((p) => p.id == e.key);
        if (match.isNotEmpty && e.value is num) {
          final val = (e.value as num).toDouble();
          if (val > 0) budgets[match.first] = val;
        }
      }
    }

    final quotaThresholds = <ProviderId, double>{};
    final rawQuotas = json['quotaThresholdsPercent'];
    if (rawQuotas is Map) {
      for (final e in rawQuotas.entries) {
        final match = ProviderId.values.where((p) => p.id == e.key);
        if (match.isNotEmpty && e.value is num) {
          final val = (e.value as num).toDouble();
          if (val > 0 && val <= 100) quotaThresholds[match.first] = val;
        }
      }
    }

    final themeIdx = (json['themeModeIndex'] as int? ?? 0)
        .clamp(0, ThemeMode.values.length - 1);

    return SettingsConfig(
      enabledProviders: enabled,
      perProviderAlerts: alerts,
      monthlyBudgetsUsd: budgets,
      quotaThresholdsPercent: quotaThresholds,
      preferredCurrency:
          (json['preferredCurrency'] as String?)?.toUpperCase() ?? 'USD',
      refreshInterval: Duration(
          minutes: (json['refreshIntervalMinutes'] as int? ?? 5).clamp(1, 60)),
      ttl: Duration(minutes: (json['ttlMinutes'] as int? ?? 5).clamp(1, 60)),
      autoRefreshEnabled: json['autoRefreshEnabled'] as bool? ?? true,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? false,
      alertThreshold:
          (json['alertThreshold'] as num? ?? 0.85).toDouble().clamp(0.5, 1.0),
      retentionDays: (json['retentionDays'] as int? ?? 90).clamp(7, 365),
      hasCompletedOnboarding: json['hasCompletedOnboarding'] as bool? ?? false,
      themeMode: ThemeMode.values[themeIdx],
    );
  }
}
