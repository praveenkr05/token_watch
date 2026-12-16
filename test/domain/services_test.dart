import 'package:flutter_test/flutter_test.dart';
import 'package:token_watch/domain/entities/data_freshness.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/entities/settings_config.dart';
import 'package:token_watch/domain/services/alert_service.dart';
import 'package:token_watch/domain/services/analytics_service.dart';

void main() {
  group('AlertService', () {
    test('does not fire quota alerts when provider has no valid limits', () {
      final service = AlertService();
      final settings = SettingsConfig.defaultConfig().copyWith(
        notificationsEnabled: true,
      );
      final alerts = service.evaluate(
        snapshots: {
          ProviderId.openai: ProviderSnapshot(
            providerId: ProviderId.openai,
            sessionUsed: 50000,
            fetchedAt: DateTime.now(),
          ),
        },
        errors: const {},
        settings: settings,
      );

      expect(alerts, isEmpty);
    });

    test('fires threshold warning and respects cooldown', () {
      final service = AlertService(cooldown: const Duration(minutes: 15));
      final settings = SettingsConfig.defaultConfig().copyWith(
        notificationsEnabled: true,
        alertThreshold: 0.85,
      );
      final snap = ProviderSnapshot(
        providerId: ProviderId.openai,
        sessionUsed: 900,
        sessionLimit: 1000,
        fetchedAt: DateTime.now(),
      );

      final first = service.evaluate(
        snapshots: {ProviderId.openai: snap},
        errors: const {},
        settings: settings,
      );
      expect(first.length, 1);
      expect(first.first.severity, AlertSeverity.warning);

      // Immediate second evaluation should be suppressed by cooldown
      final second = service.evaluate(
        snapshots: {ProviderId.openai: snap},
        errors: const {},
        settings: settings,
      );
      expect(second, isEmpty);
    });

    test('fires critical alert when quota reaches 100%', () {
      final service = AlertService();
      final settings = SettingsConfig.defaultConfig().copyWith(
        notificationsEnabled: true,
      );
      final alerts = service.evaluate(
        snapshots: {
          ProviderId.copilot: ProviderSnapshot(
            providerId: ProviderId.copilot,
            monthlyUsed: 10,
            monthlyLimit: 10,
            fetchedAt: DateTime.now(),
          ),
        },
        errors: const {},
        settings: settings,
      );

      expect(alerts.length, 1);
      expect(alerts.first.severity, AlertSeverity.critical);
    });

    test('fires warning when monthly spend reaches budget threshold', () {
      final service = AlertService();
      final settings = SettingsConfig.defaultConfig().copyWith(
        notificationsEnabled: true,
        alertThreshold: 0.85,
        monthlyBudgetsUsd: {ProviderId.openai: 100.0},
      );
      final alerts = service.evaluate(
        snapshots: {
          ProviderId.openai: ProviderSnapshot(
            providerId: ProviderId.openai,
            estimatedCost: 90.0,
            fetchedAt: DateTime.now(),
          ),
        },
        errors: const {},
        settings: settings,
      );

      expect(alerts.length, 1);
      expect(alerts.first.severity, AlertSeverity.warning);
      expect(alerts.first.title, contains('budget'));
    });
  });

  group('AnalyticsService', () {
    test('returns empty summary when no history or live data exists', () {
      final service = AnalyticsService();
      final now = DateTime.now();
      final summary = service.computeSummary(
        history: const [],
        currentSnapshots: const {},
        from: now.subtract(const Duration(days: 7)),
        to: now,
      );

      expect(summary.hasData, isFalse);
      expect(summary.totalTokens, 0);
      expect(summary.dailySeries, isEmpty);
    });

    test('aggregates real history, model breakdown, and detects spikes', () {
      final service = AnalyticsService();
      final now = DateTime(2026, 6, 10, 12);
      final history = [
        ProviderSnapshot(
          providerId: ProviderId.openai,
          sessionUsed: 1000,
          monthlyUsed: 1000,
          inputTokens: 600,
          outputTokens: 400,
          estimatedCost: 0.05,
          costIsEstimated: false,
          fetchedAt: now.subtract(const Duration(days: 3)),
        ),
        ProviderSnapshot(
          providerId: ProviderId.openai,
          sessionUsed: 1200,
          monthlyUsed: 2200,
          inputTokens: 700,
          outputTokens: 500,
          estimatedCost: 0.06,
          costIsEstimated: false,
          fetchedAt: now.subtract(const Duration(days: 2)),
        ),
        ProviderSnapshot(
          providerId: ProviderId.openai,
          sessionUsed: 1100,
          monthlyUsed: 3300,
          inputTokens: 650,
          outputTokens: 450,
          estimatedCost: 0.055,
          costIsEstimated: false,
          fetchedAt: now.subtract(const Duration(days: 1)),
        ),
        ProviderSnapshot(
          providerId: ProviderId.openai,
          sessionUsed: 5000,
          monthlyUsed: 8300,
          inputTokens: 3000,
          outputTokens: 2000,
          estimatedCost: 0.25,
          costIsEstimated: false,
          fetchedAt: now,
          modelBreakdown: const {
            'gpt-4o': ModelUsage(
              model: 'gpt-4o',
              inputTokens: 3000,
              outputTokens: 2000,
            ),
          },
        ),
      ];

      final summary = service.computeSummary(
        history: history,
        currentSnapshots: const {},
        from: now.subtract(const Duration(days: 6)),
        to: now,
      );

      expect(summary.hasData, isTrue);
      expect(summary.dailySeries.length, 4);
      expect(summary.peakTokens, 5000);
      expect(summary.hasAuthoritativeCost, isTrue);
      expect(summary.anomalyMessage, isNotNull);
      expect(summary.modelBreakdown['gpt-4o']?.totalTokens, 5000);

      final csv = service.exportCsv(history);
      expect(csv, contains('timestamp,provider'));
      expect(csv, contains('openai'));

      final jsonStr = service.exportJson(history);
      expect(jsonStr, contains('"count": 4'));
    });
  });

  group('DataFreshness & Snapshot', () {
    test('effectiveFreshness transitions live to stale past TTL', () {
      final oldSnap = ProviderSnapshot(
        providerId: ProviderId.anthropic,
        fetchedAt: DateTime.now().subtract(const Duration(minutes: 20)),
        freshness: DataFreshness.live,
      );
      expect(
        oldSnap.effectiveFreshness(const Duration(minutes: 5)),
        DataFreshness.stale,
      );
    });
  });
}
