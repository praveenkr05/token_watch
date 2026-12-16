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

class ChutesProvider extends ProviderAdapter {
  static const String _baseUrl = 'https://api.chutes.ai';
  final http.Client _client;

  ChutesProvider({http.Client? client}) : _client = client ?? http.Client();

  @override
  ProviderId get id => ProviderId.chutes;

  static const ProviderCapabilities providerCapabilities = ProviderCapabilities(
    supportsTokenUsage: false,
    supportsCostReporting: false,
    supportsQuotaLimits: true,
    supportsModelBreakdown: false,
    supportsRateLimits: true,
    supportsResetTimestamp: false,
    isFixedPlan: true,
    accountTypeDescription: 'Chutes AI API key (cpk_...).',
    limitationNote:
        'Reads subscription usage and quota limits from api.chutes.ai.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'Chutes API Key',
        hint: 'cpk_...',
        helperText: 'From chutes.ai API key settings.',
      ),
    ],
  );

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.chutes,
        name: 'chutes',
        displayName: 'Chutes',
        icon: Icons.layers_outlined,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        apiUrl: '$_baseUrl/users/me/subscription_usage',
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
        'Accept': 'application/json',
      };

  @override
  Future<CredentialValidationResult> validateCredentials(
    Map<String, String> credentials,
  ) async {
    final apiKey = credentials['api_key']?.trim() ?? '';
    if (apiKey.isEmpty) {
      return const CredentialValidationResult(
        isValid: false,
        message: 'Chutes API key is required.',
        hasUsagePermissions: false,
      );
    }

    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$_baseUrl/users/me/quotas'),
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'Chutes');

    return const CredentialValidationResult(
      isValid: true,
      message: 'Chutes API key verified.',
      accountLabel: 'Chutes Account',
      hasUsagePermissions: true,
    );
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final apiKey = context.credentials['api_key']?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      throw const ConfigurationError(
        'API key not configured for Chutes provider',
        userMessage: 'Configure your Chutes API key in Providers.',
      );
    }

    final quotasRes = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$_baseUrl/users/me/quotas'),
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(quotasRes, providerName: 'Chutes');
    final quotasJson = ProviderHttpHelper.decodeJsonObject(quotasRes);

    Map<String, dynamic>? subJson;
    try {
      final subRes = await ProviderHttpHelper.getWithRetry(
        _client,
        Uri.parse('$_baseUrl/users/me/subscription_usage'),
        headers: _headers(apiKey),
      );
      if (subRes.statusCode >= 200 && subRes.statusCode < 300) {
        subJson = ProviderHttpHelper.decodeJsonObject(subRes);
      }
    } catch (_) {
      // Subscription usage may not exist for pay-as-you-go accounts.
    }

    final used = _toDouble(
      subJson?['used'] ?? subJson?['usage'] ?? quotasJson['used'],
    );
    final limit = _toDouble(
      subJson?['limit'] ??
          subJson?['quota'] ??
          quotasJson['limit'] ??
          quotasJson['quota'],
    );
    final remaining = _toDouble(
          subJson?['remaining'] ?? quotasJson['remaining'],
        ) ??
        (limit != null && used != null ? limit - used : null);

    final parts = <String>[];
    if (used != null && limit != null && limit > 0) {
      final pct = (used / limit * 100).clamp(0, 999);
      parts.add('Quota: ${pct.toStringAsFixed(0)}% used');
    } else if (limit != null) {
      parts.add('Quota limit: ${limit.toStringAsFixed(0)}');
    }
    final plan = subJson?['plan']?.toString();
    if (plan != null && plan.isNotEmpty) {
      parts.add('Plan: $plan');
    }

    return ProviderSnapshot(
      providerId: ProviderId.chutes,
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      monthlyUsed: used?.round(),
      monthlyLimit: limit?.round(),
      rateLimitRemaining: remaining?.round(),
      rateLimitTotal: limit?.round(),
      freshness: DataFreshness.live,
      statusMessage:
          parts.isNotEmpty ? parts.join(' • ') : 'Chutes account connected.',
    );
  }

  double? _toDouble(Object? raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString());
  }

  @override
  Future<double> estimateCost(ProviderSnapshot snapshot) async {
    return snapshot.estimatedCost ?? 0.0;
  }
}
