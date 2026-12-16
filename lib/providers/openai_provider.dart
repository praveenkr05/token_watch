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

class OpenAIProvider extends ProviderAdapter {
  static const String _baseUrl = 'https://api.openai.com';
  final http.Client _client;

  OpenAIProvider({http.Client? client}) : _client = client ?? http.Client();

  @override
  ProviderId get id => ProviderId.openai;

  static const ProviderCapabilities providerCapabilities = ProviderCapabilities(
    supportsTokenUsage: true,
    supportsCostReporting: true,
    supportsQuotaLimits: false,
    supportsModelBreakdown: true,
    supportsRateLimits: false,
    supportsResetTimestamp: true,
    accountTypeDescription:
        'OpenAI Organization Admin Key (sk-admin-...) for full usage & cost reporting, or standard API key for key verification.',
    limitationNote:
        'Organization usage and cost endpoints require an Admin API key. ChatGPT Plus/Pro consumer subscriptions are not exposed via the OpenAI API.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'OpenAI API Key',
        hint: 'sk-admin-... or sk-proj-...',
        helperText:
            'Use an Organization Admin key for usage & billing metrics. Standard project keys verify connection only.',
      ),
      CredentialFieldSpec(
        key: 'org_id',
        label: 'Organization ID (Optional)',
        hint: 'org-...',
        required: false,
        secret: false,
        helperText:
            'Optional OpenAI-Organization header for multi-org accounts.',
      ),
    ],
  );

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.openai,
        name: 'openai',
        displayName: 'OpenAI',
        icon: Icons.smart_toy_outlined,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        apiUrl: '$_baseUrl/v1/organization/usage/completions',
        capabilities: providerCapabilities,
        pricing: {
          'gpt-4o_input': 0.0025,
          'gpt-4o_output': 0.01,
          'gpt-4o-mini_input': 0.00015,
          'gpt-4o-mini_output': 0.0006,
          'o3-mini_input': 0.0011,
          'o3-mini_output': 0.0044,
          'gpt-4_input': 0.03,
          'gpt-4_output': 0.06,
          'gpt-3.5-turbo_input': 0.0005,
          'gpt-3.5-turbo_output': 0.0015,
        },
      );

  @override
  SourceMode get defaultSource => SourceMode.api;

  @override
  List<SourceMode> get availableSources => [SourceMode.api];

  @override
  Map<String, double> get pricing => descriptor.pricing;

  Map<String, String> _buildHeaders(Map<String, String> credentials) {
    final apiKey = credentials['api_key'] ?? '';
    final orgId = credentials['org_id'];
    return {
      'Authorization': 'Bearer $apiKey',
      'Content-Type': 'application/json',
      if (orgId != null && orgId.trim().isNotEmpty)
        'OpenAI-Organization': orgId.trim(),
    };
  }

  @override
  Future<CredentialValidationResult> validateCredentials(
    Map<String, String> credentials,
  ) async {
    final apiKey = credentials['api_key']?.trim() ?? '';
    if (apiKey.isEmpty) {
      return const CredentialValidationResult(
        isValid: false,
        message: 'OpenAI API key is required.',
        hasUsagePermissions: false,
      );
    }

    final headers = _buildHeaders(credentials);
    final now = DateTime.now().toUtc();
    final startOfDay =
        DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/
            1000;

    final usageUri = Uri.parse(
      '$_baseUrl/v1/organization/usage/completions?start_time=$startOfDay&bucket_width=1d&limit=1',
    );
    final usageRes = await ProviderHttpHelper.getWithRetry(
      _client,
      usageUri,
      headers: headers,
    );

    if (usageRes.statusCode == 200) {
      return const CredentialValidationResult(
        isValid: true,
        message: 'Admin API key verified with full usage & cost permissions.',
        accountLabel: 'Organization Admin',
        hasUsagePermissions: true,
      );
    }

    if (usageRes.statusCode == 401 || usageRes.statusCode == 403) {
      // Check whether the key itself is valid for standard API calls
      final modelsRes = await ProviderHttpHelper.getWithRetry(
        _client,
        Uri.parse('$_baseUrl/v1/models'),
        headers: headers,
      );
      if (modelsRes.statusCode == 200) {
        return const CredentialValidationResult(
          isValid: true,
          message:
              'Standard API key verified. Organization usage & billing endpoints require an Admin key (sk-admin-...).',
          accountLabel: 'Standard Project Key',
          hasUsagePermissions: false,
        );
      }
      ProviderHttpHelper.throwIfError(modelsRes, providerName: 'OpenAI');
    }

    ProviderHttpHelper.throwIfError(usageRes, providerName: 'OpenAI');
    return const CredentialValidationResult(
      isValid: false,
      message: 'Unable to verify OpenAI credentials.',
      hasUsagePermissions: false,
    );
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final apiKey = context.credentials['api_key']?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      throw const ConfigurationError(
        'API key not configured for OpenAI provider',
        userMessage: 'Please configure your OpenAI API key in Providers.',
      );
    }

    final headers = _buildHeaders(context.credentials);
    final now = DateTime.now().toUtc();
    final startOfDay = DateTime.utc(now.year, now.month, now.day);
    final startOfWeek = startOfDay.subtract(const Duration(days: 6));
    final startOfMonth = DateTime.utc(now.year, now.month, 1);

    final startTimeSec = startOfMonth.millisecondsSinceEpoch ~/ 1000;
    final usageUri = Uri.parse(
      '$_baseUrl/v1/organization/usage/completions'
      '?start_time=$startTimeSec&bucket_width=1d&group_by=model&limit=31',
    );

    final usageRes = await ProviderHttpHelper.getWithRetry(
      _client,
      usageUri,
      headers: headers,
    );

    if (usageRes.statusCode == 401 || usageRes.statusCode == 403) {
      // Distinguish invalid key vs insufficient org-admin permissions
      final modelsRes = await ProviderHttpHelper.getWithRetry(
        _client,
        Uri.parse('$_baseUrl/v1/models'),
        headers: headers,
      );
      if (modelsRes.statusCode == 200) {
        return ProviderSnapshot(
          providerId: ProviderId.openai,
          fetchedAt: DateTime.now(),
          sourceUsed: 'api',
          freshness: DataFreshness.unavailable,
          statusMessage:
              'Standard API key verified. Usage & billing endpoints require an OpenAI Organization Admin key (sk-admin-...).',
        );
      }
      ProviderHttpHelper.throwIfError(modelsRes, providerName: 'OpenAI');
    }

    ProviderHttpHelper.throwIfError(usageRes, providerName: 'OpenAI');
    final usageJson = ProviderHttpHelper.decodeJsonObject(usageRes);

    int todayTokens = 0;
    int weekTokens = 0;
    int monthTokens = 0;
    int totalInput = 0;
    int totalOutput = 0;
    int totalCached = 0;
    int totalRequests = 0;
    final modelAccum = <String, ModelUsage>{};

    final buckets = usageJson['data'];
    if (buckets is List) {
      for (final bucket in buckets) {
        if (bucket is! Map) continue;
        final bucketStartSec = bucket['start_time'] as int? ?? 0;
        final bucketTime = DateTime.fromMillisecondsSinceEpoch(
          bucketStartSec * 1000,
          isUtc: true,
        );
        final results = bucket['results'];
        if (results is! List) continue;

        for (final item in results) {
          if (item is! Map) continue;
          final input = item['input_tokens'] as int? ?? 0;
          final output = item['output_tokens'] as int? ?? 0;
          final cached = item['input_cached_tokens'] as int? ?? 0;
          final requests = item['num_model_requests'] as int? ?? 0;
          final tokens = input + output;
          final modelName = (item['model'] as String?) ?? 'unknown';

          totalInput += input;
          totalOutput += output;
          totalCached += cached;
          totalRequests += requests;
          monthTokens += tokens;

          if (!bucketTime.isBefore(startOfWeek)) {
            weekTokens += tokens;
          }
          if (!bucketTime.isBefore(startOfDay)) {
            todayTokens += tokens;
          }

          final prev = modelAccum[modelName];
          modelAccum[modelName] = ModelUsage(
            model: modelName,
            inputTokens: (prev?.inputTokens ?? 0) + input,
            outputTokens: (prev?.outputTokens ?? 0) + output,
            cachedTokens: (prev?.cachedTokens ?? 0) + cached,
            requests: (prev?.requests ?? 0) + requests,
          );
        }
      }
    }

    // Fetch authoritative monthly costs from /v1/organization/costs
    double? authoritativeCost;
    String costCurrency = 'USD';
    try {
      final costsUri = Uri.parse(
        '$_baseUrl/v1/organization/costs?start_time=$startTimeSec&bucket_width=1d&limit=31',
      );
      final costsRes = await ProviderHttpHelper.getWithRetry(
        _client,
        costsUri,
        headers: headers,
      );
      if (costsRes.statusCode == 200) {
        final costsJson = ProviderHttpHelper.decodeJsonObject(costsRes);
        final costBuckets = costsJson['data'];
        if (costBuckets is List) {
          double sum = 0.0;
          bool foundCost = false;
          for (final bucket in costBuckets) {
            if (bucket is! Map) continue;
            final results = bucket['results'];
            if (results is! List) continue;
            for (final item in results) {
              if (item is! Map) continue;
              final amount = item['amount'];
              if (amount is Map) {
                final val = (amount['value'] as num?)?.toDouble();
                if (val != null) {
                  sum += val;
                  foundCost = true;
                }
                final curr = amount['currency'] as String?;
                if (curr != null && curr.isNotEmpty) {
                  costCurrency = curr.toUpperCase();
                }
              }
            }
          }
          if (foundCost) authoritativeCost = sum;
        }
      }
    } catch (_) {
      // Fall back to transparent token-based estimate if costs endpoint fails
    }

    final snapshot = ProviderSnapshot(
      providerId: ProviderId.openai,
      sessionUsed: todayTokens,
      weeklyUsed: weekTokens,
      monthlyUsed: monthTokens,
      inputTokens: totalInput,
      outputTokens: totalOutput,
      cachedTokens: totalCached,
      requestCount: totalRequests,
      modelBreakdown: modelAccum,
      lastReset: DateTime.utc(now.year, now.month + 1, 1),
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      estimatedCost: authoritativeCost,
      costIsEstimated: authoritativeCost == null,
      currency: costCurrency,
      freshness: DataFreshness.live,
    );

    if (authoritativeCost == null && monthTokens > 0) {
      final est = await estimateCost(snapshot);
      return snapshot.copyWith(estimatedCost: est, costIsEstimated: true);
    }
    return snapshot;
  }

  @override
  Future<double> estimateCost(ProviderSnapshot snapshot) async {
    if (snapshot.modelBreakdown.isNotEmpty) {
      double total = 0.0;
      for (final entry in snapshot.modelBreakdown.entries) {
        final model = entry.key;
        final usage = entry.value;
        final inRate = pricing['${model}_input'] ?? 0.0025;
        final outRate = pricing['${model}_output'] ?? 0.01;
        total += (usage.inputTokens / 1000.0) * inRate +
            (usage.outputTokens / 1000.0) * outRate;
      }
      return total;
    }
    final input = snapshot.inputTokens ?? ((snapshot.monthlyUsed ?? 0) ~/ 2);
    final output = snapshot.outputTokens ?? ((snapshot.monthlyUsed ?? 0) ~/ 2);
    return (input / 1000.0) * 0.0025 + (output / 1000.0) * 0.01;
  }
}
