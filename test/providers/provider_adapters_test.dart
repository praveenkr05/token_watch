import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:token_watch/data/errors.dart';
import 'package:token_watch/domain/engine/provider_registry.dart';
import 'package:token_watch/domain/entities/fetch_context.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/source_mode.dart';
import 'package:token_watch/providers/chutes_provider.dart';
import 'package:token_watch/providers/moonshot_provider.dart';
import 'package:token_watch/providers/openrouter_provider.dart';
import 'package:token_watch/providers/providers.dart';
import 'package:token_watch/providers/xai_provider.dart';
import 'package:token_watch/providers/zai_provider.dart';

void main() {
  group('Manifest-driven ProviderRegistry', () {
    setUp(ProviderRegistry.clearForTest);

    test('registers all built-in providers including CodexBar additions', () {
      registerAllProviders();
      final registry = ProviderRegistry();
      for (final id in ProviderId.values) {
        expect(registry.isRegistered(id), isTrue, reason: 'Missing $id');
        expect(registry.getDescriptor(id), isNotNull);
        expect(registry.create(id), isNotNull);
      }
    });
  });

  group('XaiProvider', () {
    test('parses inverted prepaid balance and monthly usage', () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/prepaid/balance')) {
          return http.Response(
            jsonEncode({
              'total': {'val': '-2550'},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/usage')) {
          return http.Response(
            jsonEncode({
              'timeSeries': [
                {
                  'dataPoints': [
                    {
                      'values': [
                        {'value': '4.25'},
                      ],
                    },
                    {
                      'values': [
                        {'value': '1.75'},
                      ],
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final provider = XaiProvider(client: client);
      final snapshot = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.xai,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'xai-mgmt-test', 'team_id': 'team-123'},
        ),
      );

      expect(snapshot.providerId, ProviderId.xai);
      expect(snapshot.estimatedCost, closeTo(6.0, 0.001));
      expect(snapshot.statusMessage, contains('Prepaid: \$25.50'));
      expect(snapshot.statusMessage, contains('MTD spend: \$6.00'));
    });

    test('throws AuthError on 401', () async {
      final client =
          MockClient((_) async => http.Response('Unauthorized', 401));
      final provider = XaiProvider(client: client);
      expect(
        () => provider.fetch(
          const FetchContext(
            providerId: ProviderId.xai,
            sourceMode: SourceMode.api,
            credentials: {'api_key': 'bad', 'team_id': 'team-1'},
          ),
        ),
        throwsA(isA<AuthError>()),
      );
    });
  });

  group('MoonshotProvider', () {
    test('parses balance and respects china region endpoint', () async {
      Uri? capturedUri;
      final client = MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'data': {
              'available_balance': 42.5,
              'cash_balance': 30.0,
              'voucher_balance': 12.5,
            },
          }),
          200,
        );
      });

      final provider = MoonshotProvider(client: client);
      final snapshot = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.moonshot,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'sk-moonshot', 'region': 'china'},
        ),
      );

      expect(capturedUri?.host, 'api.moonshot.cn');
      expect(snapshot.currency, 'CNY');
      expect(snapshot.statusMessage, contains('Available: 42.50'));
      expect(snapshot.statusMessage, contains('Voucher: 12.50'));
    });
  });

  group('ZaiProvider', () {
    test('parses TOKENS_LIMIT quota and reset timestamp', () async {
      final resetMs = DateTime.utc(2026, 12, 20, 12, 0).millisecondsSinceEpoch;
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'data': {
              'limits': [
                {
                  'type': 'TOKENS_LIMIT',
                  'usage': 1000000,
                  'currentValue': 250000,
                  'remaining': 750000,
                  'percentage': 25,
                  'nextResetTime': resetMs,
                },
              ],
            },
          }),
          200,
        );
      });

      final provider = ZaiProvider(client: client);
      final snapshot = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.zai,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'zai-key'},
        ),
      );

      expect(snapshot.monthlyLimit, 1000000);
      expect(snapshot.monthlyUsed, 250000);
      expect(snapshot.rateLimitReset?.millisecondsSinceEpoch, resetMs);
      expect(snapshot.statusMessage, contains('25% used'));
    });
  });

  group('ChutesProvider', () {
    test('parses quotas and subscription_usage', () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/quotas')) {
          return http.Response(
            jsonEncode({'limit': 500, 'used': 100, 'remaining': 400}),
            200,
          );
        }
        if (request.url.path.endsWith('/subscription_usage')) {
          return http.Response(
            jsonEncode({
              'plan': 'Pro',
              'used': 150,
              'limit': 1000,
              'remaining': 850,
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final provider = ChutesProvider(client: client);
      final snapshot = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.chutes,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'cpk_test'},
        ),
      );

      expect(snapshot.monthlyUsed, 150);
      expect(snapshot.monthlyLimit, 1000);
      expect(snapshot.rateLimitRemaining, 850);
      expect(snapshot.statusMessage, contains('Plan: Pro'));
    });
  });

  group('OpenRouterProvider', () {
    test('parses /activity tokens and models even when cost is 0', () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/key')) {
          return http.Response(
            jsonEncode({
              'data': {
                'usage_monthly': 0.0,
                'usage': 0.0,
                'is_free_tier': true
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/credits')) {
          return http.Response(
            jsonEncode({
              'data': {'total_credits': 0.0, 'total_usage': 0.0},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/activity')) {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'date': '2026-12-15',
                  'model': 'meta-llama/llama-3.3-70b-instruct:free',
                  'prompt_tokens': 2500000,
                  'completion_tokens': 1170000,
                  'reasoning_tokens': 0,
                  'requests': 420,
                  'usage': 0.0,
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final provider = OpenRouterProvider(client: client);
      final snapshot = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.openrouter,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'sk-or-mgmt'},
        ),
      );

      expect(snapshot.inputTokens, 2500000);
      expect(snapshot.outputTokens, 1170000);
      expect(snapshot.requestCount, 420);
      expect(snapshot.estimatedCost, 0.0);
      expect(snapshot.modelBreakdown, hasLength(1));
    });

    test('falls back cleanly when /activity returns 403 for standard key',
        () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/key')) {
          return http.Response(
            jsonEncode({
              'data': {
                'usage_monthly': 0.0,
                'is_free_tier': true,
                'free_model_daily_requests': {
                  'used': 12,
                  'limit': 50,
                  'remaining': 38,
                },
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/credits')) {
          return http.Response(
            jsonEncode({
              'data': {'total_credits': 0, 'total_usage': 0}
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/activity')) {
          return http.Response('Management key required', 403);
        }
        return http.Response('Not found', 404);
      });

      final provider = OpenRouterProvider(client: client);
      final snapshot = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.openrouter,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'sk-or-v1-standard'},
        ),
      );

      expect(snapshot.estimatedCost, 0.0);
      expect(snapshot.sessionUsed, 12);
      expect(snapshot.sessionLimit, 50);
      expect(snapshot.rateLimitRemaining, 38);
      expect(snapshot.statusMessage, contains('12 / 50 daily requests'));
    });
  });
}
