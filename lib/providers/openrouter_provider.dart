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
    supportsTokenUsage: false,
    supportsCostReporting: true,
    supportsQuotaLimits: true,
    supportsModelBreakdown: false,
    supportsRateLimits: false,
    supportsResetTimestamp: false,
    accountTypeDescription:
        'OpenRouter API Key (sk-or-...) with full real-time USD spend and credit balance telemetry.',
    limitationNote:
        'OpenRouter exposes real-time daily, weekly, monthly, and total USD spend plus remaining key credit limits via /api/v1/key and /api/v1/credits.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'OpenRouter API Key',
        hint: 'sk-or-v1-...',
        helperText: 'Standard OpenRouter key; no admin role required.',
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
    String? statusNote;

    if (data is Map) {
      final usageMonthly = (data['usage_monthly'] as num?)?.toDouble();
      final usageAll = (data['usage'] as num?)?.toDouble();
      final limit = (data['limit'] as num?)?.toDouble();
      final limitRemaining = (data['limit_remaining'] as num?)?.toDouble();
      monthlySpend = usageMonthly ?? usageAll;

      if (limit != null && limitRemaining != null) {
        statusNote =
            'Key limit: \$${limitRemaining.toStringAsFixed(2)} remaining of \$${limit.toStringAsFixed(2)}';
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
          if (totalCredits != null && totalUsage != null) {
            final remaining =
                (totalCredits - totalUsage).clamp(0.0, totalCredits);
            statusNote =
                'Account balance: \$${remaining.toStringAsFixed(2)} remaining (\$${totalUsage.toStringAsFixed(2)} / \$${totalCredits.toStringAsFixed(2)} used)';
          }
        }
      }
    } catch (_) {}

    // Represent credit usage in cents for limit progress when credit cap exists
    final int? usedCents =
        totalUsage != null ? (totalUsage * 100).round() : null;
    final int? limitCents = totalCredits != null && totalCredits > 0
        ? (totalCredits * 100).round()
        : null;

    return ProviderSnapshot(
      providerId: ProviderId.openrouter,
      monthlyUsed: usedCents,
      monthlyLimit: limitCents,
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      estimatedCost: monthlySpend ?? totalUsage,
      costIsEstimated: false,
      currency: 'USD',
      freshness: DataFreshness.live,
      statusMessage: statusNote ?? 'Live OpenRouter spend telemetry connected.',
    );
  }

  @override
  Future<double> estimateCost(ProviderSnapshot snapshot) async {
    return snapshot.estimatedCost ?? 0.0;
  }
}
