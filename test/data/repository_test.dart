import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:token_watch/data/datasources/local/secure_storage_datasource.dart';
import 'package:token_watch/data/models/provider_model.dart';
import 'package:token_watch/data/models/settings_model.dart';
import 'package:token_watch/data/models/usage_model.dart';
import 'package:token_watch/domain/entities/data_freshness.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/entities/settings_config.dart';

void main() {
  group('SecureStorageDatasource.maskSecret', () {
    test('masks long secrets keeping prefix and suffix', () {
      expect(
        SecureStorageDatasource.maskSecret('sk-proj-1234567890abcd'),
        'sk-p••••••••abcd',
      );
    });

    test('masks short secrets safely', () {
      expect(SecureStorageDatasource.maskSecret('123456'), '••••56');
    });

    test('returns empty string for empty input', () {
      expect(SecureStorageDatasource.maskSecret('   '), '');
    });
  });

  group('Data Model Round-trips', () {
    test('ProviderModel preserves snapshot fields through JSON', () {
      final snap = ProviderSnapshot(
        providerId: ProviderId.openai,
        sessionUsed: 100,
        weeklyUsed: 500,
        monthlyUsed: 2000,
        inputTokens: 1200,
        outputTokens: 800,
        cachedTokens: 200,
        requestCount: 15,
        estimatedCost: 0.42,
        costIsEstimated: false,
        freshness: DataFreshness.live,
        fetchedAt: DateTime.utc(2026, 6, 1, 12),
        sourceUsed: 'api',
        modelBreakdown: const {
          'gpt-4o': ModelUsage(
            model: 'gpt-4o',
            inputTokens: 1200,
            outputTokens: 800,
          ),
        },
      );

      final model = ProviderModel.fromEntity(snap);
      final roundTrip = ProviderModel.fromJson(model.toJson()).toEntity();

      expect(roundTrip.providerId, ProviderId.openai);
      expect(roundTrip.monthlyUsed, 2000);
      expect(roundTrip.inputTokens, 1200);
      expect(roundTrip.outputTokens, 800);
      expect(roundTrip.costIsEstimated, isFalse);
      expect(roundTrip.modelBreakdown['gpt-4o']?.totalTokens, 2000);
    });

    test('UsageModel preserves nullable limits without fabricating zeroes', () {
      final snap = ProviderSnapshot(
        providerId: ProviderId.anthropic,
        monthlyUsed: 3000,
        fetchedAt: DateTime.utc(2026, 6, 1),
        sourceUsed: 'api',
      );
      final model = UsageModel.fromEntity(snap);
      final roundTrip = UsageModel.fromJson(model.toJson()).toEntity();

      expect(roundTrip.monthlyUsed, 3000);
      expect(roundTrip.monthlyLimit, isNull);
    });

    test('SettingsModel round-trips all fields', () {
      final config = SettingsConfig.defaultConfig().copyWith(
        themeMode: ThemeMode.dark,
        notificationsEnabled: true,
        alertThreshold: 0.9,
        retentionDays: 180,
        autoRefreshEnabled: false,
      );
      final model = SettingsModel.fromEntity(config);
      final roundTrip = SettingsModel.fromJson(model.toJson()).toEntity();

      expect(roundTrip.themeMode, ThemeMode.dark);
      expect(roundTrip.notificationsEnabled, isTrue);
      expect(roundTrip.alertThreshold, 0.9);
      expect(roundTrip.retentionDays, 180);
      expect(roundTrip.autoRefreshEnabled, isFalse);
    });
  });
}
