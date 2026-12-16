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

class GoogleProvider extends ProviderAdapter {
  static const String _baseUrl = 'https://generativelanguage.googleapis.com';
  final http.Client _client;

  GoogleProvider({http.Client? client}) : _client = client ?? http.Client();

  @override
  ProviderId get id => ProviderId.google;

  static const ProviderCapabilities providerCapabilities = ProviderCapabilities(
    supportsTokenUsage: false,
    supportsCostReporting: false,
    supportsQuotaLimits: false,
    supportsModelBreakdown: false,
    supportsRateLimits: false,
    supportsResetTimestamp: false,
    accountTypeDescription:
        'Google AI Studio Gemini API Key (AIza...) for key & model access verification.',
    limitationNote:
        'Google AI Studio (Gemini API) does not expose a token-usage or billing REST endpoint. Usage & billing for Vertex AI / Cloud projects are reported in Google Cloud Console.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'Google AI Studio API Key',
        hint: 'AIza...',
        helperText:
            'Verifies API key and available Gemini models via generativelanguage.googleapis.com.',
      ),
    ],
  );

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.google,
        name: 'google',
        displayName: 'Google Gemini',
        icon: Icons.auto_awesome_outlined,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        apiUrl: '$_baseUrl/v1beta/models',
        capabilities: providerCapabilities,
        pricing: {
          'gemini-2.5-pro_input': 0.00125,
          'gemini-2.5-pro_output': 0.01,
          'gemini-2.5-flash_input': 0.00015,
          'gemini-2.5-flash_output': 0.0006,
          'gemini-2.0-flash_input': 0.0001,
          'gemini-2.0-flash_output': 0.0004,
          'gemini-1.5-pro_input': 0.00125,
          'gemini-1.5-pro_output': 0.005,
        },
      );

  @override
  SourceMode get defaultSource => SourceMode.api;

  @override
  List<SourceMode> get availableSources => [SourceMode.api];

  @override
  Map<String, double> get pricing => descriptor.pricing;

  Map<String, String> _headers(String apiKey) => {
        'x-goog-api-key': apiKey,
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
        message: 'Google AI Studio API key is required.',
        hasUsagePermissions: false,
      );
    }

    final uri = Uri.parse('$_baseUrl/v1beta/models?pageSize=20');
    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      uri,
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'Google Gemini');

    final json = ProviderHttpHelper.decodeJsonObject(res);
    final models = json['models'];
    final count = models is List ? models.length : 0;

    return CredentialValidationResult(
      isValid: true,
      message:
          'Google AI Studio key verified ($count models accessible). Note: Gemini API does not expose token usage metrics.',
      accountLabel: 'Google AI Studio',
      hasUsagePermissions: false,
    );
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final apiKey = context.credentials['api_key']?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      throw const ConfigurationError(
        'API key not configured for Google Gemini provider',
        userMessage:
            'Please configure your Google Gemini API key in Providers.',
      );
    }

    final uri = Uri.parse('$_baseUrl/v1beta/models?pageSize=20');
    final res = await ProviderHttpHelper.getWithRetry(
      _client,
      uri,
      headers: _headers(apiKey),
    );
    ProviderHttpHelper.throwIfError(res, providerName: 'Google Gemini');

    final json = ProviderHttpHelper.decodeJsonObject(res);
    final models = json['models'];
    final count = models is List ? models.length : 0;

    return ProviderSnapshot(
      providerId: ProviderId.google,
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      freshness: DataFreshness.unavailable,
      statusMessage:
          'API key verified ($count Gemini models accessible). Google AI Studio does not expose token usage or billing endpoints; check Google Cloud Console for Vertex AI usage.',
    );
  }

  @override
  Future<double> estimateCost(ProviderSnapshot snapshot) async {
    final input = snapshot.inputTokens ?? 0;
    final output = snapshot.outputTokens ?? 0;
    if (input == 0 && output == 0) return 0.0;
    return (input / 1000.0) * 0.00015 + (output / 1000.0) * 0.0006;
  }
}
