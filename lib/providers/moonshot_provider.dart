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

class MoonshotProvider extends ProviderAdapter {
  static const String _intlBaseUrl = 'https://api.moonshot.ai';
  static const String _cnBaseUrl = 'https://api.moonshot.cn';
  final http.Client _client;

  MoonshotProvider({http.Client? client}) : _client = client ?? http.Client();

  @override
  ProviderId get id => ProviderId.moonshot;

  static const ProviderCapabilities providerCapabilities = ProviderCapabilities(
    supportsTokenUsage: false,
    supportsCostReporting: true,
    supportsQuotaLimits: false,
    supportsModelBreakdown: false,
    supportsRateLimits: false,
    supportsResetTimestamp: false,
    accountTypeDescription: 'Moonshot (Kimi) API key.',
    limitationNote:
        'Reports live cash, voucher, and available balance via /v1/users/me/balance.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'Moonshot API Key',
        hint: 'sk-...',
        helperText: 'From platform.moonshot.ai or platform.moonshot.cn.',
      ),
      CredentialFieldSpec(
        key: 'region',
        label: 'Region (optional)',
        hint: 'international or china',
        required: false,
        secret: false,
        helperText: 'Defaults to international (api.moonshot.ai).',
      ),
    ],
  );

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.moonshot,
        name: 'moonshot',
        displayName: 'Moonshot',
        icon: Icons.nightlight_round,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        apiUrl: '$_intlBaseUrl/v1/users/me/balance',
        capabilities: providerCapabilities,
        pricing: {
          'kimi-k2_input': 0.0006,
          'kimi-k2_output': 0.0025,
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
    if (region == 'china' || region == 'cn') {
      return _cnBaseUrl;
    }
    return _intlBaseUrl;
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
        message: 'Moonshot API key is required.',
        hasUsagePermissions: false,
      );
    }

    final baseUrl = _baseUrlFor(credentials);
    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$baseUrl/v1/users/me/balance'),
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'Moonshot');
    final json = ProviderHttpHelper.decodeJsonObject(res);
    final data = json['data'] as Map<String, dynamic>?;
    final available = _toDouble(data?['available_balance']);

    return CredentialValidationResult(
      isValid: true,
      message: available != null
          ? 'Connected. Available balance: ${available.toStringAsFixed(2)}'
          : 'Moonshot API key verified.',
      accountLabel: baseUrl == _cnBaseUrl ? 'China (.cn)' : 'Global (.ai)',
      hasUsagePermissions: true,
    );
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final apiKey = context.credentials['api_key']?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      throw const ConfigurationError(
        'API key not configured for Moonshot provider',
        userMessage: 'Configure your Moonshot API key in Providers.',
      );
    }

    final baseUrl = _baseUrlFor(context.credentials);
    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$baseUrl/v1/users/me/balance'),
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'Moonshot');
    final json = ProviderHttpHelper.decodeJsonObject(res);
    final data = json['data'] as Map<String, dynamic>?;

    final available = _toDouble(data?['available_balance']);
    final cash = _toDouble(data?['cash_balance']);
    final voucher = _toDouble(data?['voucher_balance']);

    final parts = <String>[];
    if (available != null) {
      parts.add('Available: ${available.toStringAsFixed(2)}');
    }
    if (cash != null) {
      parts.add('Cash: ${cash.toStringAsFixed(2)}');
    }
    if (voucher != null && voucher > 0) {
      parts.add('Voucher: ${voucher.toStringAsFixed(2)}');
    }

    return ProviderSnapshot(
      providerId: ProviderId.moonshot,
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      currency: baseUrl == _cnBaseUrl ? 'CNY' : 'USD',
      freshness: DataFreshness.live,
      statusMessage:
          parts.isNotEmpty ? parts.join(' • ') : 'Moonshot account connected.',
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
