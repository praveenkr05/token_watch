/// Specification for a credential field required or optionally used by a provider.
class CredentialFieldSpec {
  final String key;
  final String label;
  final String hint;
  final bool required;
  final bool secret;
  final String? helperText;

  const CredentialFieldSpec({
    required this.key,
    required this.label,
    required this.hint,
    this.required = true,
    this.secret = true,
    this.helperText,
  });
}

/// Explicit capability declaration for a provider adapter.
class ProviderCapabilities {
  final bool supportsTokenUsage;
  final bool supportsCostReporting;
  final bool supportsQuotaLimits;
  final bool supportsModelBreakdown;
  final bool supportsRateLimits;
  final bool supportsResetTimestamp;
  final bool isFixedPlan;
  final String accountTypeDescription;
  final String limitationNote;
  final List<CredentialFieldSpec> credentialFields;

  const ProviderCapabilities({
    this.supportsTokenUsage = false,
    this.supportsCostReporting = false,
    this.supportsQuotaLimits = false,
    this.supportsModelBreakdown = false,
    this.supportsRateLimits = false,
    this.supportsResetTimestamp = false,
    this.isFixedPlan = false,
    required this.accountTypeDescription,
    required this.limitationNote,
    required this.credentialFields,
  });
}
