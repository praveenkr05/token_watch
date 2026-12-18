import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:token_watch/data/errors.dart';
import 'package:token_watch/domain/engine/provider_registry.dart';
import 'package:token_watch/domain/entities/data_freshness.dart';
import 'package:token_watch/domain/entities/fetch_context.dart';
import 'package:token_watch/domain/entities/provider_capabilities.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/entities/source_mode.dart';
import 'package:token_watch/providers/base_provider.dart';
import 'package:token_watch/providers/provider_http_helper.dart';

class OpenRouterProvider extends ProviderAdapter {
  static const String _baseUrl = 'https://openrouter.ai/api/v1';
  final http.Client _client;

  OpenRouterProvider({http.Client? client}) : _client = client ?? http.Client();

  @override
  ProviderId get id => ProviderId.openrouter;

  static const ProviderCapabilities providerCapabilities = ProviderCapabilities(
    supportsTokenUsage: true,
    supportsCostReporting: true,
    supportsQuotaLimits: true,
    supportsModelBreakdown: true,
    supportsRateLimits: false,
    supportsResetTimestamp: false,
    accountTypeDescription: 'OpenRouter API Key (sk-or-...) or Management Key.',
    limitationNote:
        'Standard keys report USD spend and credit limits (/key, /credits). Token & model history (/activity) requires an OpenRouter Management key.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'OpenRouter API Key',
        hint: 'sk-or-v1-...',
        helperText: 'Standard key for spend, or Management key for tokens.',
      ),
    ],
  );

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.openrouter,
        name: 'openrouter',
        displayName: 'OpenRouter',
        icon: Icons.route_outlined,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        apiUrl: '$_baseUrl/key',
        capabilities: providerCapabilities,
        pricing: {},
      );

  @override
  SourceMode get defaultSource => SourceMode.api;

  @override
  List<SourceMode> get availableSources => [SourceMode.api];

  @override
  Map<String, double> get pricing => descriptor.pricing;

  Map<String, String> _headers(String apiKey) => {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      };

  @override
  Future<CredentialValidationResult> validateCredentials(
    Map<String, String> credentials,
  ) async {
    final apiKey = credentials['api_key']?.trim() ?? '';
    if (apiKey.isEmpty) {
      return const CredentialValidationResult(
        isValid: false,
        message: 'OpenRouter API key is required.',
        hasUsagePermissions: false,
      );
    }

    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$_baseUrl/key'),
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'OpenRouter');
    final json = ProviderHttpHelper.decodeJsonObject(res);
    final data = json['data'];
    final label = data is Map ? (data['label'] as String?) : null;
    final isFree =
        data is Map ? (data['is_free_tier'] as bool? ?? false) : false;

    return CredentialValidationResult(
      isValid: true,
      message:
          'OpenRouter key verified${label != null ? ' ($label)' : ''}. Live USD spending and credit limits enabled.',
      accountLabel: isFree ? 'Free Tier' : 'Paid Credits',
      hasUsagePermissions: true,
    );
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final apiKey = context.credentials['api_key']?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      throw const ConfigurationError(
        'API key not configured for OpenRouter provider',
        userMessage: 'Please configure your OpenRouter API key in Providers.',
      );
    }

    final headers = _headers(apiKey);
    final keyRes = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$_baseUrl/key'),
      headers: headers,
    );
    ProviderHttpHelper.throwIfError(keyRes, providerName: 'OpenRouter');
    final keyJson = ProviderHttpHelper.decodeJsonObject(keyRes);
    final data = keyJson['data'];

    double? monthlySpend;
    double? totalCredits;
    double? totalUsage;
    int? freeDailyUsed;
    int? freeDailyLimit;
    int? freeDailyRemaining;
    String? statusNote;

    if (data is Map) {
      final usageMonthly = (data['usage_monthly'] as num?)?.toDouble();
      final usageAll = (data['usage'] as num?)?.toDouble();
      final limit = (data['limit'] as num?)?.toDouble();
      final limitRemaining = (data['limit_remaining'] as num?)?.toDouble();
      monthlySpend = usageMonthly ?? usageAll;

      final freeDaily = data['free_model_daily_requests'];
      if (freeDaily is Map) {
        freeDailyUsed = (freeDaily['used'] as num?)?.toInt();
        freeDailyLimit = (freeDaily['limit'] as num?)?.toInt();
        freeDailyRemaining = (freeDaily['remaining'] as num?)?.toInt();
      }

      if (limit != null && limitRemaining != null) {
        statusNote =
            'Key limit: \$${limitRemaining.toStringAsFixed(2)} remaining of \$${limit.toStringAsFixed(2)}';
      } else if (freeDailyLimit != null && freeDailyUsed != null) {
        statusNote =
            'Free tier: $freeDailyUsed / $freeDailyLimit daily requests'
            '${freeDailyRemaining != null ? ' ($freeDailyRemaining left)' : ''}';
      }
    }

    try {
      final creditsRes = await ProviderHttpHelper.getWithRetry(
        _client,
        Uri.parse('$_baseUrl/credits'),
        headers: headers,
      );
      if (creditsRes.statusCode == 200) {
        final creditsJson = ProviderHttpHelper.decodeJsonObject(creditsRes);
        final cData = creditsJson['data'];
        if (cData is Map) {
          totalCredits = (cData['total_credits'] as num?)?.toDouble();
          totalUsage = (cData['total_usage'] as num?)?.toDouble();
          if (totalCredits != null && totalCredits > 0 && totalUsage != null) {
            final remaining =
                (totalCredits - totalUsage).clamp(0.0, totalCredits);
            statusNote =
                'Account balance: \$${remaining.toStringAsFixed(2)} remaining (\$${totalUsage.toStringAsFixed(2)} / \$${totalCredits.toStringAsFixed(2)} used)';
          }
        }
      }
    } catch (_) {}

    // Best-effort token & model activity (available with OpenRouter Management keys)
    int? inputTokens;
    int? outputTokens;
    int? requestCount;
    final modelBreakdown = <String, ModelUsage>{};
    try {
      final activityRes = await ProviderHttpHelper.getWithRetry(
        _client,
        Uri.parse('$_baseUrl/activity'),
        headers: headers,
      );
      if (activityRes.statusCode == 200) {
        final activityJson = ProviderHttpHelper.decodeJsonObject(activityRes);
        final rows = activityJson['data'];
        if (rows is List && rows.isNotEmpty) {
          int inSum = 0;
          int outSum = 0;
          int reqSum = 0;
          for (final item in rows) {
            if (item is! Map) continue;
            final promptTok = (item['prompt_tokens'] as num?)?.toInt() ?? 0;
            final compTok = (item['completion_tokens'] as num?)?.toInt() ?? 0;
            final reasonTok = (item['reasoning_tokens'] as num?)?.toInt() ?? 0;
            final reqs = (item['requests'] as num?)?.toInt() ?? 0;
            final rowCost = (item['usage'] as num?)?.toDouble();
            final modelName = item['model']?.toString() ?? 'unknown';

            inSum += promptTok;
            outSum += compTok + reasonTok;
            reqSum += reqs;

            final prev = modelBreakdown[modelName];
            modelBreakdown[modelName] = ModelUsage(
              model: modelName,
              inputTokens: (prev?.inputTokens ?? 0) + promptTok,
              outputTokens: (prev?.outputTokens ?? 0) + compTok + reasonTok,
              requests: (prev?.requests ?? 0) + reqs,
              cost:
                  rowCost != null ? (prev?.cost ?? 0.0) + rowCost : prev?.cost,
            );
          }
          inputTokens = inSum;
          outputTokens = outSum;
          requestCount = reqSum;
        }
      }
    } catch (_) {}

    // Represent credit usage in cents for limit progress when credit cap exists
    final int? usedCents =
        totalUsage != null ? (totalUsage * 100).round() : null;
    final int? limitCents = totalCredits != null && totalCredits > 0
        ? (totalCredits * 100).round()
        : null;
    final int? totalTokens = (inputTokens != null || outputTokens != null)
        ? (inputTokens ?? 0) + (outputTokens ?? 0)
        : null;

    final effectiveCost = monthlySpend ?? totalUsage;
    final effectiveStatus = statusNote ??
        (totalTokens != null && totalTokens > 0
            ? '$totalTokens tokens${requestCount != null ? ' • $requestCount reqs' : ''}'
            : 'Connected');

    return ProviderSnapshot(
      providerId: ProviderId.openrouter,
      sessionUsed: freeDailyUsed,
      sessionLimit: freeDailyLimit,
      monthlyUsed: limitCents != null ? usedCents : totalTokens,
      monthlyLimit: limitCents,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
      requestCount: requestCount ?? freeDailyUsed,
      modelBreakdown: modelBreakdown,
      rateLimitRemaining: freeDailyRemaining,
      rateLimitTotal: freeDailyLimit,
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      estimatedCost: effectiveCost,
      costIsEstimated: false,
      currency: 'USD',
      freshness: DataFreshness.live,
      statusMessage: effectiveStatus,
    );
  }

  @override
  Future<double> estimateCost(ProviderSnapshot snapshot) async {
    return snapshot.estimatedCost ?? 0.0;
  }
}
