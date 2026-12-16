import 'dart:async';
import 'dart:convert';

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

class XaiProvider extends ProviderAdapter {
  static const String _baseUrl = 'https://management-api.x.ai';
  final http.Client _client;

  XaiProvider({http.Client? client}) : _client = client ?? http.Client();

  @override
  ProviderId get id => ProviderId.xai;

  static const ProviderCapabilities providerCapabilities = ProviderCapabilities(
    supportsTokenUsage: false,
    supportsCostReporting: true,
    supportsQuotaLimits: false,
    supportsModelBreakdown: false,
    supportsRateLimits: false,
    supportsResetTimestamp: false,
    accountTypeDescription: 'xAI Management API key & Team ID.',
    limitationNote:
        'Reports prepaid credit balance and team billing spend via xAI Management API.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'Management API Key',
        hint: 'xai-mgmt-...',
        helperText: 'From console.x.ai team management settings.',
      ),
      CredentialFieldSpec(
        key: 'team_id',
        label: 'Team ID',
        hint: 'team_...',
        secret: false,
        helperText: 'Your xAI Console Team UUID.',
      ),
    ],
  );

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.xai,
        name: 'xai',
        displayName: 'xAI',
        icon: Icons.close_rounded,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        apiUrl: '$_baseUrl/v1/billing/teams/{team_id}/prepaid/balance',
        capabilities: providerCapabilities,
        pricing: {
          'grok-3_input': 0.003,
          'grok-3_output': 0.015,
          'grok-3-mini_input': 0.0003,
          'grok-3-mini_output': 0.0005,
        },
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
        'Content-Type': 'application/json',
      };

  @override
  Future<CredentialValidationResult> validateCredentials(
    Map<String, String> credentials,
  ) async {
    final apiKey = credentials['api_key']?.trim() ?? '';
    final teamId = credentials['team_id']?.trim() ?? '';
    if (apiKey.isEmpty || teamId.isEmpty) {
      return const CredentialValidationResult(
        isValid: false,
        message: 'Management API key and Team ID are required.',
        hasUsagePermissions: false,
      );
    }

    final uri = Uri.parse(
      '$_baseUrl/v1/billing/teams/${Uri.encodeComponent(teamId)}/prepaid/balance',
    );
    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      uri,
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'xAI');
    final json = ProviderHttpHelper.decodeJsonObject(res);
    final balanceUsd = _parsePrepaidBalanceUsd(json);

    return CredentialValidationResult(
      isValid: true,
      message: balanceUsd != null
          ? 'Connected. Prepaid balance: \$${balanceUsd.toStringAsFixed(2)}'
          : 'xAI Management API connected.',
      accountLabel: 'Team $teamId',
      hasUsagePermissions: true,
    );
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final apiKey = context.credentials['api_key']?.trim();
    final teamId = context.credentials['team_id']?.trim();
    if (apiKey == null || apiKey.isEmpty || teamId == null || teamId.isEmpty) {
      throw const ConfigurationError(
        'Credentials missing for xAI provider',
        userMessage: 'Configure your xAI Management key and Team ID.',
      );
    }

    final encodedTeam = Uri.encodeComponent(teamId);
    final balanceRes = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$_baseUrl/v1/billing/teams/$encodedTeam/prepaid/balance'),
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(balanceRes, providerName: 'xAI');
    final balanceJson = ProviderHttpHelper.decodeJsonObject(balanceRes);
    final balanceUsd = _parsePrepaidBalanceUsd(balanceJson);

    double? monthlySpend;
    try {
      final now = DateTime.now().toUtc();
      final monthStart = DateTime.utc(now.year, now.month, 1);
      final usageRes = await ProviderHttpHelper.postWithRetry(
        _client,
        Uri.parse('$_baseUrl/v1/billing/teams/$encodedTeam/usage'),
        headers: _headers(apiKey),
        body: jsonEncode({
          'analyticsRequest': {
            'timeRange': {
              'startTime': monthStart.toIso8601String(),
              'endTime': now.toIso8601String(),
              'timezone': 'Etc/GMT',
            },
            'timeUnit': 'TIME_UNIT_DAY',
            'values': [
              {'name': 'usd', 'aggregation': 'AGGREGATION_SUM'},
            ],
          },
        }),
      );
      if (usageRes.statusCode >= 200 && usageRes.statusCode < 300) {
        final usageJson = ProviderHttpHelper.decodeJsonObject(usageRes);
        monthlySpend = _parseUsageSpendUsd(usageJson);
      }
    } catch (_) {
      // Usage analytics endpoint is optional; prepaid balance still succeeds.
    }

    final parts = <String>[];
    if (balanceUsd != null) {
      parts.add('Prepaid: \$${balanceUsd.toStringAsFixed(2)}');
    }
    if (monthlySpend != null) {
      parts.add('MTD spend: \$${monthlySpend.toStringAsFixed(2)}');
    }

    return ProviderSnapshot(
      providerId: ProviderId.xai,
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      estimatedCost: monthlySpend,
      costIsEstimated: false,
      currency: 'USD',
      freshness: DataFreshness.live,
      statusMessage: parts.isNotEmpty
          ? parts.join(' • ')
          : 'xAI Management API connected.',
    );
  }

  /// xAI stores prepaid balance as an inverted string integer in cents
  /// (e.g. "-1000" means $10.00 remaining).
  double? _parsePrepaidBalanceUsd(Map<String, dynamic> json) {
    final total = json['total'];
    if (total is Map) {
      final raw = total['val']?.toString();
      final cents = raw != null ? double.tryParse(raw) : null;
      if (cents != null) {
        return -cents / 100.0;
      }
    }
    return null;
  }

  double? _parseUsageSpendUsd(Map<String, dynamic> json) {
    final timeSeries = json['timeSeries'];
    if (timeSeries is! List) return null;
    double sum = 0.0;
    bool found = false;
    for (final series in timeSeries) {
      if (series is Map && series['dataPoints'] is List) {
        for (final pt in series['dataPoints'] as List) {
          if (pt is Map && pt['values'] is List) {
            for (final v in pt['values'] as List) {
              if (v is Map) {
                final val = double.tryParse(v['value']?.toString() ?? '');
                if (val != null) {
                  sum += val;
                  found = true;
                }
              }
            }
          }
        }
      }
    }
    return found ? sum : null;
  }

  @override
  Future<double> estimateCost(ProviderSnapshot snapshot) async {
    return snapshot.estimatedCost ?? 0.0;
  }
}
