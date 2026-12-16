import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:token_watch/data/errors.dart';
import 'package:token_watch/domain/engine/fetch_orchestrator.dart';
import 'package:token_watch/domain/engine/fetch_pipeline.dart';
import 'package:token_watch/domain/engine/provider_registry.dart';
import 'package:token_watch/domain/entities/data_freshness.dart';
import 'package:token_watch/domain/entities/fetch_context.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/entities/source_mode.dart';
import 'package:token_watch/domain/strategies/api_strategy.dart';
import 'package:token_watch/domain/strategies/fallback_strategy.dart';
import 'package:token_watch/providers/base_provider.dart';

class _FakeAdapter extends ProviderAdapter {
  final Future<ProviderSnapshot> Function(FetchContext) onFetch;
  _FakeAdapter(this.onFetch);

  @override
  ProviderId get id => ProviderId.openai;

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.openai,
        name: 'openai',
        displayName: 'OpenAI',
        icon: Icons.smart_toy_outlined,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        pricing: {},
      );

  @override
  SourceMode get defaultSource => SourceMode.api;

  @override
  List<SourceMode> get availableSources => [SourceMode.api];

  @override
  Map<String, double> get pricing => const {};

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) => onFetch(context);

  @override
  Future<double> estimateCost(ProviderSnapshot snapshot) async => 0.0;

  @override
  Future<CredentialValidationResult> validateCredentials(
    Map<String, String> credentials,
  ) async =>
      const CredentialValidationResult(isValid: true, message: 'OK');
}

void main() {
  tearDown(() {
    ProviderRegistry.clearForTest();
  });

  group('FetchPipeline', () {
    test('falls back to cached data on network error', () async {
      final cached = ProviderSnapshot(
        providerId: ProviderId.openai,
        sessionUsed: 1500,
        fetchedAt: DateTime.now().subtract(const Duration(minutes: 10)),
        freshness: DataFreshness.live,
      );

      final pipeline = FetchPipeline(
        strategies: [
          ApiStrategy(
            fetcher: (_) async => throw const NetworkError('Offline'),
          ),
          FallbackStrategy(
            cacheLookup: (_) async => cached,
            ttl: const Duration(minutes: 5),
          ),
        ],
      );

      final result = await pipeline.execute(
        const FetchContext(
          providerId: ProviderId.openai,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'sk-test'},
        ),
      );

      expect(result.isSuccess, isTrue);
      expect(result.snapshot?.sessionUsed, 1500);
      expect(result.snapshot?.freshness, DataFreshness.stale);
      expect(result.snapshot?.sourceUsed, 'cache');
    });

    test('does not fall back on AuthError', () async {
      final pipeline = FetchPipeline(
        strategies: [
          ApiStrategy(
            fetcher: (_) async => throw const AuthError(401, 'Invalid key'),
          ),
          FallbackStrategy(
            cacheLookup: (_) async => ProviderSnapshot(
              providerId: ProviderId.openai,
              sessionUsed: 999,
              fetchedAt: DateTime.now(),
            ),
          ),
        ],
      );

      final result = await pipeline.execute(
        const FetchContext(
          providerId: ProviderId.openai,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'sk-bad'},
        ),
      );

      expect(result.isSuccess, isFalse);
      expect(result.error, isA<AuthError>());
      expect(result.attempts.length, 1);
    });
  });

  group('FetchOrchestrator', () {
    test(
      'deduplicates concurrent in-flight refreshes for same provider',
      () async {
        int calls = 0;
        ProviderRegistry.register(
          ProviderId.openai,
          const ProviderDescriptor(
            id: ProviderId.openai,
            name: 'openai',
            displayName: 'OpenAI',
            icon: Icons.smart_toy_outlined,
            defaultSource: SourceMode.api,
            availableSources: [SourceMode.api],
            pricing: {},
          ),
          () => _FakeAdapter((_) async {
            calls++;
            await Future<void>.delayed(const Duration(milliseconds: 50));
            return ProviderSnapshot(
              providerId: ProviderId.openai,
              sessionUsed: 42,
              fetchedAt: DateTime.now(),
            );
          }),
        );

        final orchestrator = FetchOrchestrator(registry: ProviderRegistry());
        final results = await Future.wait([
          orchestrator.refreshProviderWithOutcome(
            ProviderId.openai,
            credentials: const {'api_key': 'sk-test'},
          ),
          orchestrator.refreshProviderWithOutcome(
            ProviderId.openai,
            credentials: const {'api_key': 'sk-test'},
          ),
        ]);

        expect(calls, 1);
        expect(results[0].snapshot?.sessionUsed, 42);
        expect(results[1].snapshot?.sessionUsed, 42);
      },
    );
  });
}
