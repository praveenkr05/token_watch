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

class ZaiProvider extends ProviderAdapter {
  static const String _globalBaseUrl = 'https://api.z.ai';
  static const String _cnBaseUrl = 'https://open.bigmodel.cn';
  final http.Client _client;

  ZaiProvider({http.Client? client}) : _client = client ?? http.Client();

  @override
  ProviderId get id => ProviderId.zai;

  static const ProviderCapabilities providerCapabilities = ProviderCapabilities(
    supportsTokenUsage: true,
    supportsCostReporting: false,
    supportsQuotaLimits: true,
    supportsModelBreakdown: false,
    supportsRateLimits: false,
    supportsResetTimestamp: true,
    isFixedPlan: true,
    accountTypeDescription: 'z.ai / Zhipu GLM API key.',
    limitationNote:
        'Queries quota limits and reset times via /api/monitor/usage/quota/limit.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'z.ai API Key',
        hint: 'Enter z.ai or BigModel API key',
        helperText: 'From z.ai or open.bigmodel.cn.',
      ),
      CredentialFieldSpec(
        key: 'region',
        label: 'Region (optional)',
        hint: 'global or bigmodel-cn',
        required: false,
        secret: false,
        helperText: 'Defaults to global (api.z.ai).',
      ),
    ],
  );

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.zai,
        name: 'zai',
        displayName: 'z.ai',
        icon: Icons.bolt_rounded,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        apiUrl: '$_globalBaseUrl/api/monitor/usage/quota/limit',
        capabilities: providerCapabilities,
        pricing: {
          'glm-4.5_input': 0.0006,
          'glm-4.5_output': 0.0022,
        },
      );

  @override
  SourceMode get defaultSource => SourceMode.api;

  @override
  List<SourceMode> get availableSources => [SourceMode.api];

  @override
  Map<String, double> get pricing => descriptor.pricing;

  String _baseUrlFor(Map<String, String> credentials) {
    final region = (credentials['region'] ?? '').trim().toLowerCase();
    if (region == 'china' || region == 'cn' || region == 'bigmodel-cn') {
      return _cnBaseUrl;
    }
    return _globalBaseUrl;
  }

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
        message: 'z.ai API key is required.',
        hasUsagePermissions: false,
      );
    }

    final baseUrl = _baseUrlFor(credentials);
    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$baseUrl/api/monitor/usage/quota/limit'),
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'z.ai');
    ProviderHttpHelper.decodeJsonObject(res);

    return CredentialValidationResult(
      isValid: true,
      message: 'z.ai quota endpoint verified.',
      accountLabel: baseUrl == _cnBaseUrl ? 'BigModel CN' : 'z.ai Global',
      hasUsagePermissions: true,
    );
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final apiKey = context.credentials['api_key']?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      throw const ConfigurationError(
        'API key not configured for z.ai provider',
        userMessage: 'Configure your z.ai API key in Providers.',
      );
    }

    final baseUrl = _baseUrlFor(context.credentials);
    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$baseUrl/api/monitor/usage/quota/limit'),
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'z.ai');
    final json = ProviderHttpHelper.decodeJsonObject(res);
    final data = json['data'] as Map<String, dynamic>?;
    final limits = data?['limits'];

    double? used;
    double? limit;
    double? remaining;
    DateTime? resetAt;
    String statusMessage = 'z.ai connected.';

    if (limits is List && limits.isNotEmpty) {
      Map<String, dynamic>? primary;
      for (final item in limits) {
        if (item is Map<String, dynamic> && item['type'] == 'TOKENS_LIMIT') {
          primary = item;
          break;
        }
      }
      primary ??= limits.first is Map
          ? Map<String, dynamic>.from(limits.first as Map)
          : null;

      if (primary != null) {
        final totalVal = _toDouble(primary['usage']);
        final currentVal = _toDouble(primary['currentValue']);
        final remVal = _toDouble(primary['remaining']);
        final pctVal = _toDouble(primary['percentage']);
        final nextResetMs = primary['nextResetTime'];

        if (totalVal != null && totalVal > 0) {
          limit = totalVal;
          used = currentVal ?? (remVal != null ? totalVal - remVal : null);
          remaining = remVal ?? (used != null ? totalVal - used : null);
        } else if (pctVal != null) {
          limit = 100.0;
          used = pctVal;
          remaining = 100.0 - pctVal;
        }

        if (nextResetMs is int && nextResetMs > 0) {
          resetAt = DateTime.fromMillisecondsSinceEpoch(nextResetMs);
        } else if (nextResetMs is num && nextResetMs > 0) {
          resetAt = DateTime.fromMillisecondsSinceEpoch(nextResetMs.toInt());
        }

        final typeLabel = primary['type']?.toString() ?? 'QUOTA';
        if (pctVal != null) {
          statusMessage = '$typeLabel: ${pctVal.toStringAsFixed(0)}% used';
        } else if (used != null && limit != null) {
          statusMessage =
              '$typeLabel: ${used.toStringAsFixed(0)} / ${limit.toStringAsFixed(0)}';
        }
      }
    }

    return ProviderSnapshot(
      providerId: ProviderId.zai,
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      monthlyUsed: used?.round(),
      monthlyLimit: limit?.round(),
      rateLimitRemaining: remaining?.round(),
      rateLimitTotal: limit?.round(),
      rateLimitReset: resetAt,
      freshness: DataFreshness.live,
      statusMessage: statusMessage,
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
