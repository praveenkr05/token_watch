import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:token_watch/data/errors.dart';
import 'package:token_watch/domain/entities/data_freshness.dart';
import 'package:token_watch/domain/entities/fetch_context.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/source_mode.dart';
import 'package:token_watch/providers/anthropic_provider.dart';
import 'package:token_watch/providers/copilot_provider.dart';
import 'package:token_watch/providers/deepseek_provider.dart';
import 'package:token_watch/providers/google_provider.dart';
import 'package:token_watch/providers/openai_provider.dart';
import 'package:token_watch/providers/openrouter_provider.dart';
import 'package:token_watch/providers/provider_http_helper.dart';

void main() {
  group('OpenAIProvider', () {
    test('parses official org usage and costs endpoints', () async {
      final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
      final client = MockClient((req) async {
        if (req.url.path.contains('/organization/usage/completions')) {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'start_time': nowSec,
                  'results': [
                    {
                      'input_tokens': 1200,
                      'output_tokens': 300,
                      'input_cached_tokens': 200,
                      'num_model_requests': 4,
                      'model': 'gpt-4o',
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path.contains('/organization/costs')) {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'results': [
                    {
                      'amount': {'value': 0.125, 'currency': 'usd'},
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final provider = OpenAIProvider(client: client);
      final snap = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.openai,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'sk-admin-test'},
        ),
      );

      expect(snap.freshness, DataFreshness.live);
      expect(snap.inputTokens, 1200);
      expect(snap.outputTokens, 300);
      expect(snap.cachedTokens, 200);
      expect(snap.requestCount, 4);
      expect(snap.estimatedCost, closeTo(0.125, 0.0001));
      expect(snap.costIsEstimated, isFalse);
      expect(snap.modelBreakdown['gpt-4o']?.totalTokens, 1500);
    });

    test(
      'reports unavailable instead of fake usage for standard project key',
      () async {
        final client = MockClient((req) async {
          if (req.url.path.contains('/organization/usage')) {
            return http.Response('{"error": {"message": "Forbidden"}}', 403);
          }
          if (req.url.path == '/v1/models') {
            return http.Response('{"data": []}', 200);
          }
          return http.Response('{}', 404);
        });

        final provider = OpenAIProvider(client: client);
        final snap = await provider.fetch(
          const FetchContext(
            providerId: ProviderId.openai,
            sourceMode: SourceMode.api,
            credentials: {'api_key': 'sk-proj-test'},
          ),
        );

        expect(snap.freshness, DataFreshness.unavailable);
        expect(snap.sessionUsed, isNull);
        expect(snap.statusMessage, contains('Admin key'));
      },
    );

    test('throws AuthError on 401', () async {
      final client = MockClient(
        (_) async => http.Response('Unauthorized', 401),
      );
      final provider = OpenAIProvider(client: client);

      expect(
        () => provider.fetch(
          const FetchContext(
            providerId: ProviderId.openai,
            sourceMode: SourceMode.api,
            credentials: {'api_key': 'sk-invalid'},
          ),
        ),
        throwsA(isA<AuthError>()),
      );
    });
  });

  group('AnthropicProvider', () {
    test('parses admin usage_report and cost_report', () async {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final client = MockClient((req) async {
        if (req.url.path.contains('/usage_report/messages')) {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'starting_at': nowIso,
                  'results': [
                    {
                      'uncached_input_tokens': 2000,
                      'cache_read_input_tokens': 500,
                      'output_tokens': 800,
                      'model': 'claude-3-5-sonnet',
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path.contains('/cost_report')) {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'results': [
                    {'amount': '42.5'}, // 42.5 cents = $0.425
                  ],
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final provider = AnthropicProvider(client: client);
      final snap = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.anthropic,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'sk-ant-admin-test'},
        ),
      );

      expect(snap.freshness, DataFreshness.live);
      expect(snap.inputTokens, 2500);
      expect(snap.outputTokens, 800);
      expect(snap.cachedTokens, 500);
      expect(snap.estimatedCost, closeTo(0.425, 0.0001));
      expect(snap.costIsEstimated, isFalse);
    });
  });

  group('GoogleProvider', () {
    test('verifies AI Studio key without fabricating token usage', () async {
      final client = MockClient((req) async {
        expect(req.headers['x-goog-api-key'], 'AIza-test');
        return http.Response(
          jsonEncode({
            'models': [
              {'name': 'models/gemini-2.5-flash'},
              {'name': 'models/gemini-2.5-pro'},
            ],
          }),
          200,
        );
      });

      final provider = GoogleProvider(client: client);
      final snap = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.google,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'AIza-test'},
        ),
      );

      expect(snap.freshness, DataFreshness.unavailable);
      expect(snap.sessionUsed, isNull);
      expect(snap.statusMessage, contains('2 Gemini models'));
    });
  });

  group('CopilotProvider', () {
    test('fetches org Copilot billing seats when org is provided', () async {
      final client = MockClient((req) async {
        if (req.url.path == '/user') {
          return http.Response(jsonEncode({'login': 'octocat'}), 200);
        }
        if (req.url.path == '/orgs/acme/copilot/billing') {
          return http.Response(
            jsonEncode({
              'seat_breakdown': {'total': 25, 'active_this_cycle': 18},
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final provider = CopilotProvider(client: client);
      final snap = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.copilot,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'ghp_test', 'org': 'acme'},
        ),
      );

      expect(snap.freshness, DataFreshness.live);
      expect(snap.monthlyUsed, 18);
      expect(snap.monthlyLimit, 25);
    });
  });

  group('OpenRouterProvider', () {
    test('fetches monthly spend and credit balance', () async {
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/key')) {
          return http.Response(
            jsonEncode({
              'data': {
                'label': 'prod-key',
                'usage_monthly': 12.34,
                'is_free_tier': false,
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/credits')) {
          return http.Response(
            jsonEncode({
              'data': {
                'total_credits': 50.0,
                'total_usage': 12.34,
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final provider = OpenRouterProvider(client: client);
      final snap = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.openrouter,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'sk-or-v1-test'},
        ),
      );

      expect(snap.freshness, DataFreshness.live);
      expect(snap.estimatedCost, closeTo(12.34, 0.001));
      expect(snap.costIsEstimated, isFalse);
      expect(snap.monthlyUsed, 1234);
      expect(snap.monthlyLimit, 5000);
    });
  });

  group('DeepSeekProvider', () {
    test('fetches user balance and availability', () async {
      final client = MockClient((req) async {
        if (req.url.path == '/user/balance') {
          return http.Response(
            jsonEncode({
              'is_available': true,
              'balance_infos': [
                {
                  'currency': 'USD',
                  'total_balance': '18.50',
                  'topped_up_balance': '15.00',
                  'granted_balance': '3.50',
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final provider = DeepSeekProvider(client: client);
      final snap = await provider.fetch(
        const FetchContext(
          providerId: ProviderId.deepseek,
          sourceMode: SourceMode.api,
          credentials: {'api_key': 'sk-ds-test'},
        ),
      );

      expect(snap.freshness, DataFreshness.live);
      expect(snap.currency, 'USD');
      expect(snap.statusMessage, contains('18.50'));
    });
  });

  group('ProviderHttpHelper.sanitizeMessage', () {
    test('redacts bearer tokens and API key prefixes', () {
      const leaked =
          'Failed with Bearer abcdef123456 and sk-proj-supersecretkey12345';
      final sanitized = ProviderHttpHelper.sanitizeMessage(leaked);
      expect(sanitized, isNot(contains('abcdef123456')));
      expect(sanitized, isNot(contains('supersecretkey12345')));
      expect(sanitized, contains('[REDACTED]'));
    });
  });
}
