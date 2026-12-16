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

class AnthropicProvider extends ProviderAdapter {
  static const String _baseUrl = 'https://api.anthropic.com';
  static const String _apiVersion = '2023-06-01';
  final http.Client _client;

  AnthropicProvider({http.Client? client}) : _client = client ?? http.Client();

  @override
  ProviderId get id => ProviderId.anthropic;

  static const ProviderCapabilities providerCapabilities = ProviderCapabilities(
    supportsTokenUsage: true,
    supportsCostReporting: true,
    supportsQuotaLimits: false,
    supportsModelBreakdown: true,
    supportsRateLimits: true,
    supportsResetTimestamp: true,
    accountTypeDescription:
        'Anthropic Admin API Key (sk-ant-admin-...) for organization usage & cost reports, or standard API key for key verification.',
    limitationNote:
        'Anthropic usage and cost reporting endpoints require an Organization Admin API key (sk-ant-admin-...). Standard workspace keys cannot query organization usage.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'Anthropic API Key',
        hint: 'sk-ant-admin-... or sk-ant-api03-...',
        helperText:
            'Use an Admin API key for usage & cost reports. Standard keys verify connection only.',
      ),
    ],
  );

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.anthropic,
        name: 'anthropic',
        displayName: 'Anthropic',
        icon: Icons.psychology_outlined,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        apiUrl: '$_baseUrl/v1/organizations/usage_report/messages',
        capabilities: providerCapabilities,
        pricing: {
          'claude-3-7-sonnet_input': 0.003,
          'claude-3-7-sonnet_output': 0.015,
          'claude-3-5-sonnet_input': 0.003,
          'claude-3-5-sonnet_output': 0.015,
          'claude-3-5-haiku_input': 0.0008,
          'claude-3-5-haiku_output': 0.004,
          'claude-3-opus_input': 0.015,
          'claude-3-opus_output': 0.075,
        },
      );

  @override
  SourceMode get defaultSource => SourceMode.api;

  @override
  List<SourceMode> get availableSources => [SourceMode.api];

  @override
  Map<String, double> get pricing => descriptor.pricing;

  Map<String, String> _headers(String apiKey) => {
        'x-api-key': apiKey,
        'anthropic-version': _apiVersion,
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
        message: 'Anthropic API key is required.',
        hasUsagePermissions: false,
      );
    }

    final now = DateTime.now().toUtc();
    final start = DateTime.utc(now.year, now.month, now.day).toIso8601String();
    final adminUri = Uri.parse(
      '$_baseUrl/v1/organizations/usage_report/messages?starting_at=$start&bucket_width=1d&limit=1',
    );
    final adminRes = await ProviderHttpHelper.getWithRetry(
      _client,
      adminUri,
      headers: _headers(apiKey),
    );

    if (adminRes.statusCode == 200) {
      return const CredentialValidationResult(
        isValid: true,
        message: 'Admin API key verified with full usage & cost permissions.',
        accountLabel: 'Organization Admin',
        hasUsagePermissions: true,
      );
    }

    if (adminRes.statusCode == 401 || adminRes.statusCode == 403) {
      final modelsRes = await ProviderHttpHelper.getWithRetry(
        _client,
        Uri.parse('$_baseUrl/v1/models'),
        headers: _headers(apiKey),
      );
      if (modelsRes.statusCode == 200) {
        return const CredentialValidationResult(
          isValid: true,
          message:
              'Standard API key verified. Usage & cost reports require an Anthropic Admin key (sk-ant-admin-...).',
          accountLabel: 'Standard API Key',
          hasUsagePermissions: false,
        );
      }
      ProviderHttpHelper.throwIfError(modelsRes, providerName: 'Anthropic');
    }

    ProviderHttpHelper.throwIfError(adminRes, providerName: 'Anthropic');
    return const CredentialValidationResult(
      isValid: false,
      message: 'Unable to verify Anthropic credentials.',
      hasUsagePermissions: false,
    );
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final apiKey = context.credentials['api_key']?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      throw const ConfigurationError(
        'API key not configured for Anthropic provider',
        userMessage: 'Please configure your Anthropic API key in Providers.',
      );
    }

    final headers = _headers(apiKey);
    final now = DateTime.now().toUtc();
    final startOfDay = DateTime.utc(now.year, now.month, now.day);
    final startOfWeek = startOfDay.subtract(const Duration(days: 6));
    final startOfMonth = DateTime.utc(now.year, now.month, 1);

    final usageUri = Uri.parse(
      '$_baseUrl/v1/organizations/usage_report/messages'
      '?starting_at=${Uri.encodeComponent(startOfMonth.toIso8601String())}'
      '&bucket_width=1d&group_by[]=model',
    );

    final usageRes = await ProviderHttpHelper.getWithRetry(
      _client,
      usageUri,
      headers: headers,
    );

    if (usageRes.statusCode == 401 || usageRes.statusCode == 403) {
      final modelsRes = await ProviderHttpHelper.getWithRetry(
        _client,
        Uri.parse('$_baseUrl/v1/models'),
        headers: headers,
      );
      if (modelsRes.statusCode == 200) {
        return ProviderSnapshot(
          providerId: ProviderId.anthropic,
          fetchedAt: DateTime.now(),
          sourceUsed: 'api',
          freshness: DataFreshness.unavailable,
          statusMessage:
              'Standard API key verified. Organization usage and cost reporting require an Anthropic Admin key (sk-ant-admin-...).',
        );
      }
      ProviderHttpHelper.throwIfError(modelsRes, providerName: 'Anthropic');
    }

    ProviderHttpHelper.throwIfError(usageRes, providerName: 'Anthropic');
    final usageJson = ProviderHttpHelper.decodeJsonObject(usageRes);

    int todayTokens = 0;
    int weekTokens = 0;
    int monthTokens = 0;
    int totalInput = 0;
    int totalOutput = 0;
    int totalCached = 0;
    final modelAccum = <String, ModelUsage>{};

    final buckets = usageJson['data'];
    if (buckets is List) {
      for (final bucket in buckets) {
        if (bucket is! Map) continue;
        final startingAt = bucket['starting_at'] as String?;
        final bucketTime =
            startingAt != null ? DateTime.tryParse(startingAt) : null;
        final results = bucket['results'];
        if (results is! List) continue;

        for (final item in results) {
          if (item is! Map) continue;
          final uncachedIn = item['uncached_input_tokens'] as int? ?? 0;
          final cacheReadIn = item['cache_read_input_tokens'] as int? ?? 0;
          final input = uncachedIn + cacheReadIn;
          final output = item['output_tokens'] as int? ?? 0;
          final tokens = input + output;
          final modelName = (item['model'] as String?) ?? 'unknown';

          totalInput += input;
          totalOutput += output;
          totalCached += cacheReadIn;
          monthTokens += tokens;

          if (bucketTime != null && !bucketTime.isBefore(startOfWeek)) {
            weekTokens += tokens;
          }
          if (bucketTime != null && !bucketTime.isBefore(startOfDay)) {
            todayTokens += tokens;
          }

          final prev = modelAccum[modelName];
          modelAccum[modelName] = ModelUsage(
            model: modelName,
            inputTokens: (prev?.inputTokens ?? 0) + input,
            outputTokens: (prev?.outputTokens ?? 0) + output,
            cachedTokens: (prev?.cachedTokens ?? 0) + cacheReadIn,
            requests: prev?.requests ?? 0,
          );
        }
      }
    }

    // Fetch authoritative costs from /v1/organizations/cost_report
    double? authoritativeCost;
    try {
      final costUri = Uri.parse(
        '$_baseUrl/v1/organizations/cost_report'
        '?starting_at=${Uri.encodeComponent(startOfMonth.toIso8601String())}'
        '&bucket_width=1d',
      );
      final costRes = await ProviderHttpHelper.getWithRetry(
        _client,
        costUri,
        headers: headers,
      );
      if (costRes.statusCode == 200) {
        final costJson = ProviderHttpHelper.decodeJsonObject(costRes);
        final costBuckets = costJson['data'];
        if (costBuckets is List) {
          double cents = 0.0;
          bool found = false;
          for (final bucket in costBuckets) {
            if (bucket is! Map) continue;
            final results = bucket['results'];
            if (results is! List) continue;
            for (final item in results) {
              if (item is! Map) continue;
              final amountStr = item['amount']?.toString();
              final parsed =
                  amountStr != null ? double.tryParse(amountStr) : null;
              if (parsed != null) {
                // Anthropic cost_report returns amount in USD cents as string
                cents += parsed;
                found = true;
              }
            }
          }
          if (found) authoritativeCost = cents / 100.0;
        }
      }
    } catch (_) {}

    final snapshot = ProviderSnapshot(
      providerId: ProviderId.anthropic,
      sessionUsed: todayTokens,
      weeklyUsed: weekTokens,
      monthlyUsed: monthTokens,
      inputTokens: totalInput,
      outputTokens: totalOutput,
      cachedTokens: totalCached,
      modelBreakdown: modelAccum,
      lastReset: DateTime.utc(now.year, now.month + 1, 1),
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      estimatedCost: authoritativeCost,
      costIsEstimated: authoritativeCost == null,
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
        final inRate = pricing['${model}_input'] ?? 0.003;
        final outRate = pricing['${model}_output'] ?? 0.015;
        total += (usage.inputTokens / 1000.0) * inRate +
            (usage.outputTokens / 1000.0) * outRate;
      }
      return total;
    }
    final input = snapshot.inputTokens ?? ((snapshot.monthlyUsed ?? 0) ~/ 2);
    final output = snapshot.outputTokens ?? ((snapshot.monthlyUsed ?? 0) ~/ 2);
    return (input / 1000.0) * 0.003 + (output / 1000.0) * 0.015;
  }
}
