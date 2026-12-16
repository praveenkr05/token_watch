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

class CopilotProvider extends ProviderAdapter {
  static const String _baseUrl = 'https://api.github.com';
  final http.Client _client;

  CopilotProvider({http.Client? client}) : _client = client ?? http.Client();

  @override
  ProviderId get id => ProviderId.copilot;

  static const ProviderCapabilities providerCapabilities = ProviderCapabilities(
    supportsTokenUsage: false,
    supportsCostReporting: false,
    supportsQuotaLimits: true,
    supportsModelBreakdown: false,
    supportsRateLimits: false,
    supportsResetTimestamp: false,
    isFixedPlan: true,
    accountTypeDescription:
        'GitHub Personal Access Token (PAT) with optional Organization slug for Copilot Enterprise/Business billing & seat metrics.',
    limitationNote:
        'GitHub exposes Copilot billing & metrics only at the Organization level (requires manage_billing:copilot or read:org scope). Individual Copilot subscription usage is not exposed via public REST API.',
    credentialFields: [
      CredentialFieldSpec(
        key: 'api_key',
        label: 'GitHub Personal Access Token',
        hint: 'ghp_... or github_pat_...',
        helperText: 'Used to authenticate against api.github.com.',
      ),
      CredentialFieldSpec(
        key: 'org',
        label: 'GitHub Organization (Optional)',
        hint: 'my-org',
        required: false,
        secret: false,
        helperText:
            'Provide an org slug to fetch /orgs/{org}/copilot/billing & metrics.',
      ),
    ],
  );

  @override
  ProviderDescriptor get descriptor => const ProviderDescriptor(
        id: ProviderId.copilot,
        name: 'copilot',
        displayName: 'GitHub Copilot',
        icon: Icons.code_outlined,
        defaultSource: SourceMode.api,
        availableSources: [SourceMode.api],
        apiUrl: '$_baseUrl/orgs/{org}/copilot/billing',
        capabilities: providerCapabilities,
        pricing: {
          'copilot_individual': 10.0,
          'copilot_business': 19.0,
          'copilot_enterprise': 39.0,
        },
      );

  @override
  SourceMode get defaultSource => SourceMode.api;

  @override
  List<SourceMode> get availableSources => [SourceMode.api];

  @override
  Map<String, double> get pricing => descriptor.pricing;

  String? _extractToken(Map<String, String> credentials) {
    final key = credentials['api_key']?.trim();
    if (key != null && key.isNotEmpty) return key;
    final legacy = credentials['github_token']?.trim();
    if (legacy != null && legacy.isNotEmpty) return legacy;
    return null;
  }

  Map<String, String> _headers(String token) => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
      };

  @override
  Future<CredentialValidationResult> validateCredentials(
    Map<String, String> credentials,
  ) async {
    final token = _extractToken(credentials);
    if (token == null) {
      return const CredentialValidationResult(
        isValid: false,
        message: 'GitHub Personal Access Token is required.',
        hasUsagePermissions: false,
      );
    }

    final userRes = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$_baseUrl/user'),
      headers: _headers(token),
    );
    ProviderHttpHelper.throwIfError(userRes, providerName: 'GitHub Copilot');
    final userJson = ProviderHttpHelper.decodeJsonObject(userRes);
    final login = userJson['login'] as String? ?? 'unknown';

    final org = credentials['org']?.trim();
    if (org != null && org.isNotEmpty) {
      final billingRes = await ProviderHttpHelper.getWithRetry(
        _client,
        Uri.parse('$_baseUrl/orgs/$org/copilot/billing'),
        headers: _headers(token),
      );
      if (billingRes.statusCode == 200) {
        return CredentialValidationResult(
          isValid: true,
          message:
              'GitHub token verified for @$login with Copilot billing access for "$org".',
          accountLabel: '@$login ($org)',
          hasUsagePermissions: true,
        );
      }
      return CredentialValidationResult(
        isValid: true,
        message:
            'GitHub token verified for @$login, but org "$org" Copilot billing returned HTTP ${billingRes.statusCode}.',
        accountLabel: '@$login',
        hasUsagePermissions: false,
      );
    }

    return CredentialValidationResult(
      isValid: true,
      message:
          'GitHub token verified for @$login. Add an Organization slug to fetch org Copilot seat & metrics data.',
      accountLabel: '@$login',
      hasUsagePermissions: false,
    );
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final token = _extractToken(context.credentials);
    if (token == null) {
      throw const ConfigurationError(
        'GitHub token not configured for Copilot provider',
        userMessage: 'Please configure your GitHub token in Providers.',
      );
    }

    final headers = _headers(token);
    final userRes = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$_baseUrl/user'),
      headers: headers,
    );
    ProviderHttpHelper.throwIfError(userRes, providerName: 'GitHub Copilot');
    final userJson = ProviderHttpHelper.decodeJsonObject(userRes);
    final login = userJson['login'] as String? ?? 'unknown';

    final org = context.credentials['org']?.trim();
    if (org == null || org.isEmpty) {
      return ProviderSnapshot(
        providerId: ProviderId.copilot,
        fetchedAt: DateTime.now(),
        sourceUsed: 'api',
        freshness: DataFreshness.unavailable,
        statusMessage:
            'Authenticated as @$login. Individual Copilot subscription usage is not exposed by GitHub API; configure an Organization slug for org seat & metrics reporting.',
      );
    }

    final billingRes = await ProviderHttpHelper.getWithRetry(
      _client,
      Uri.parse('$_baseUrl/orgs/$org/copilot/billing'),
      headers: headers,
    );

    if (billingRes.statusCode == 401 ||
        billingRes.statusCode == 403 ||
        billingRes.statusCode == 404) {
      return ProviderSnapshot(
        providerId: ProviderId.copilot,
        fetchedAt: DateTime.now(),
        sourceUsed: 'api',
        freshness: DataFreshness.unavailable,
        statusMessage:
            'Authenticated as @$login, but organization "$org" Copilot billing is inaccessible (HTTP ${billingRes.statusCode}). Ensure manage_billing:copilot scope is granted.',
      );
    }

    ProviderHttpHelper.throwIfError(billingRes, providerName: 'GitHub Copilot');
    final billingJson = ProviderHttpHelper.decodeJsonObject(billingRes);
    final seatBreakdown = billingJson['seat_breakdown'];
    int? activeSeats;
    int? totalSeats;
    if (seatBreakdown is Map) {
      totalSeats = seatBreakdown['total'] as int?;
      activeSeats = seatBreakdown['active_this_cycle'] as int?;
    }

    return ProviderSnapshot(
      providerId: ProviderId.copilot,
      monthlyUsed: activeSeats,
      monthlyLimit: totalSeats,
      fetchedAt: DateTime.now(),
      sourceUsed: 'api',
      freshness: DataFreshness.live,
      statusMessage: totalSeats != null
          ? 'Org "$org": ${activeSeats ?? 0} active / $totalSeats Copilot seats this cycle.'
          : 'Org "$org" Copilot billing connected.',
    );
  }

  @override
  Future<double> estimateCost(ProviderSnapshot snapshot) async {
    return 0.0;
  }
}
