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

class DeepSeekProvider extends ProviderAdapter {
  static const String _baseUrl = 'https://api.deepseek.com';
  final http.Client _client;

  DeepSeekProvider({http.Client? client}) : _client = client ?? http.Client();

  @override
  ProviderId get id => ProviderId.deepseek;

  static const ProviderCapabilities providerCapabilities = ProviderCapabilities(
    supportsTokenUsage: false,
    supportsCostReporting: true,
    supportsQuotaLimits: false,
    supportsModelBreakdown: false,
    supportsRateLimits: false,
    supportsResetTimestamp: false,
    accountTypeDescription:
        'DeepSeek API Key for live account credit balance and availability checks.',
    limitationNote:
        'DeepSeek exposes real-time account balance (total, granted, and topped-up balance) via /user/balance. Per-day token breakdowns are shown in the DeepSeek Platform console.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'DeepSeek API Key',
        hint: 'sk-...',
        helperText: 'Queries https://api.deepseek.com/user/balance.',
      ),
    ],
  );

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.deepseek,
        name: 'deepseek',
        displayName: 'DeepSeek',
        icon: Icons.search_outlined,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        apiUrl: '$_baseUrl/user/balance',
        capabilities: providerCapabilities,
        pricing: {
          'deepseek-chat_input': 0.00027,
          'deepseek-chat_output': 0.0011,
          'deepseek-reasoner_input': 0.00055,
          'deepseek-reasoner_output': 0.00219,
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
      };

  @override
  Future<CredentialValidationResult> validateCredentials(
    Map<String, String> credentials,
  ) async {
    final apiKey = credentials['api_key']?.trim() ?? '';
    if (apiKey.isEmpty) {
      return const CredentialValidationResult(
        isValid: false,
        message: 'DeepSeek API key is required.',
        hasUsagePermissions: false,
      );
    }

    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$_baseUrl/user/balance'),
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'DeepSeek');
    final json = ProviderHttpHelper.decodeJsonObject(res);
    final isAvailable = json['is_available'] as bool? ?? false;

    return CredentialValidationResult(
      isValid: true,
      message: isAvailable
          ? 'DeepSeek API key verified. Account balance is available.'
          : 'DeepSeek API key verified, but account balance is currently exhausted.',
      accountLabel: isAvailable ? 'Active Balance' : 'Zero Balance',
      hasUsagePermissions: true,
    );
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final apiKey = context.credentials['api_key']?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      throw const ConfigurationError(
        'API key not configured for DeepSeek provider',
        userMessage: 'Please configure your DeepSeek API key in Providers.',
      );
    }

    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$_baseUrl/user/balance'),
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'DeepSeek');
    final json = ProviderHttpHelper.decodeJsonObject(res);
    final isAvailable = json['is_available'] as bool? ?? false;
    final infos = json['balance_infos'];

    String currency = 'USD';
    double? totalBalance;
    double? toppedUp;
    double? granted;

    if (infos is List && infos.isNotEmpty) {
      // Prefer USD entry if multiple currencies are present
      Map? chosen;
      for (final item in infos) {
        if (item is Map && item['currency'] == 'USD') {
          chosen = item;
          break;
        }
      }
      chosen ??= infos.first is Map ? infos.first as Map : null;
      if (chosen != null) {
        currency = chosen['currency'] as String? ?? 'USD';
        totalBalance =
            double.tryParse(chosen['total_balance']?.toString() ?? '');
        toppedUp =
            double.tryParse(chosen['topped_up_balance']?.toString() ?? '');
        granted = double.tryParse(chosen['granted_balance']?.toString() ?? '');
      }
    }

    final statusMsg = totalBalance != null
        ? 'Balance: $currency ${totalBalance.toStringAsFixed(2)}'
            '${toppedUp != null || granted != null ? ' (Topped-up: ${(toppedUp ?? 0).toStringAsFixed(2)}, Granted: ${(granted ?? 0).toStringAsFixed(2)})' : ''}'
            ' • ${isAvailable ? 'Available' : 'Exhausted'}'
        : 'DeepSeek account connected (${isAvailable ? 'Available' : 'Exhausted'}).';

    return ProviderSnapshot(
      providerId: ProviderId.deepseek,
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      currency: currency,
      freshness: DataFreshness.live,
      statusMessage: statusMsg,
    );
  }

  @override
  Future<double> estimateCost(ProviderSnapshot snapshot) async {
    return snapshot.estimatedCost ?? 0.0;
  }
}
