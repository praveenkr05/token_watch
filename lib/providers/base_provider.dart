import 'dart:async';
import 'package:token_watch/domain/engine/provider_registry.dart';
import 'package:token_watch/domain/entities/fetch_context.dart';
import 'package:token_watch/domain/entities/provider_capabilities.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/entities/source_mode.dart';

/// Result of validating a provider's credentials.
class CredentialValidationResult {
  final bool isValid;
  final String message;
  final String? accountLabel;
  final bool hasUsagePermissions;

  const CredentialValidationResult({
    required this.isValid,
    required this.message,
    this.accountLabel,
    this.hasUsagePermissions = true,
  });
}

/// Abstract base interface for provider adapters.
abstract class ProviderAdapter {
  ProviderId get id;
  ProviderDescriptor get descriptor;
  SourceMode get defaultSource;
  List<SourceMode> get availableSources;
  ProviderCapabilities get capabilities => descriptor.capabilities;
  Future<ProviderSnapshot> fetch(FetchContext context);
  Map<String, double> get pricing;
  Future<double> estimateCost(ProviderSnapshot snapshot);

  /// Validates credentials without fabricating usage data.
  Future<CredentialValidationResult> validateCredentials(
    Map<String, String> credentials,
  );
}
