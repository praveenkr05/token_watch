import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:token_watch/core/constants/app_colors.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/presentation/providers/api_keys_provider.dart';
import 'package:token_watch/presentation/providers/engine_provider.dart';
import 'package:token_watch/presentation/providers/settings_provider.dart';
import 'package:token_watch/presentation/providers/usage_provider.dart';
import 'package:token_watch/presentation/widgets/common/provider_icon.dart';
import 'package:token_watch/presentation/widgets/common/token_glass_card.dart';
import 'package:token_watch/providers/base_provider.dart';

class ConnectProviderScreen extends ConsumerStatefulWidget {
  final String providerIdString;

  const ConnectProviderScreen({super.key, required this.providerIdString});

  @override
  ConsumerState<ConnectProviderScreen> createState() =>
      _ConnectProviderScreenState();
}

class _ConnectProviderScreenState extends ConsumerState<ConnectProviderScreen> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, bool> _obscure = {};
  CredentialValidationResult? _validationResult;
  bool _loadedExisting = false;

  ProviderId get _providerId => ProviderId.values.firstWhere(
        (e) => e.id == widget.providerIdString,
        orElse: () => ProviderId.openai,
      );

  @override
  void initState() {
    super.initState();
    _initFields();
  }

  Future<void> _initFields() async {
    final descriptor =
        ref.read(providerRegistryProvider).getDescriptor(_providerId);
    final fields = descriptor?.capabilities.credentialFields ?? const [];
    for (final f in fields) {
      _controllers[f.key] = TextEditingController();
      _obscure[f.key] = f.secret;
    }

    final existing = await ref
        .read(apiKeysNotifierProvider.notifier)
        .loadCredentialsForProvider(_providerId);
    if (!mounted) return;
    for (final entry in existing.entries) {
      _controllers[entry.key]?.text = entry.value;
    }
    setState(() => _loadedExisting = true);
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, String> _collectValues() => {
        for (final entry in _controllers.entries)
          entry.key: entry.value.text.trim(),
      };

  Future<void> _testConnection() async {
    final result = await ref
        .read(apiKeysNotifierProvider.notifier)
        .validateCredentials(_providerId, _collectValues());
    if (!mounted) return;
    setState(() => _validationResult = result);
  }

  Future<void> _saveAndContinue() async {
    final values = _collectValues();
    final apiKey = values['api_key'] ?? '';
    if (apiKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the required API key.')),
      );
      return;
    }

    try {
      await ref
          .read(apiKeysNotifierProvider.notifier)
          .saveCredentials(_providerId, values);
      await ref
          .read(settingsNotifierProvider.notifier)
          .toggleProvider(_providerId, true);
      await ref
          .read(usageNotifierProvider.notifier)
          .refreshProvider(_providerId);

      if (!mounted) return;
      context.pushReplacement('/provider/${_providerId.id}');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save credentials: $e')),
      );
    }
  }

  Future<void> _disconnect() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Disconnect ${_providerId.displayName}?'),
        content: const Text(
          'This removes stored credentials from secure storage on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref
        .read(apiKeysNotifierProvider.notifier)
        .deleteCredentials(_providerId);
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/providers');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final descriptor =
        ref.watch(providerRegistryProvider).getDescriptor(_providerId);
    final caps = descriptor?.capabilities;
    final apiKeysState = ref.watch(apiKeysNotifierProvider);
    final isTesting = apiKeysState.isTesting(_providerId);
    final isSaving = apiKeysState.isSaving(_providerId);
    final isAlreadyConfigured = apiKeysState.isConfigured(_providerId);

    return Scaffold(
      appBar: AppBar(
        title: Text('Connect ${_providerId.displayName}'),
        actions: [
          if (isAlreadyConfigured)
            IconButton(
              tooltip: 'Remove credentials',
              onPressed: _disconnect,
              icon: Icon(Icons.delete_outline_rounded, color: cs.error),
            ),
        ],
      ),
      body: !_loadedExisting
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: AppSpacing.pagePadding,
              children: [
                // Compact Provider Header
                TokenGlassCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      ProviderIcon(providerId: _providerId, radius: 20),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _providerId.displayName,
                              style: theme.textTheme.titleMedium,
                            ),
                            Text(
                              'Keychain / Keystore encrypted',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Credentials & Actions (immediately accessible)
                TokenGlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Credentials', style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.sm),
                      for (final field
                          in caps?.credentialFields ?? const []) ...[
                        TextField(
                          controller: _controllers[field.key],
                          obscureText: _obscure[field.key] ?? false,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            labelText: field.label,
                            hintText: field.hint,
                            helperText: field.helperText,
                            helperMaxLines: 2,
                            suffixIcon: field.secret
                                ? IconButton(
                                    icon: Icon(
                                      (_obscure[field.key] ?? true)
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _obscure[field.key] =
                                            !(_obscure[field.key] ?? true);
                                      });
                                    },
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (_validationResult != null) ...[
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          decoration: BoxDecoration(
                            color: (_validationResult!.isValid
                                    ? AppColors.success
                                    : AppColors.error)
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusSm,
                            ),
                            border: Border.all(
                              color: (_validationResult!.isValid
                                      ? AppColors.success
                                      : AppColors.error)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                _validationResult!.isValid
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.error_outline_rounded,
                                size: 18,
                                color: _validationResult!.isValid
                                    ? AppColors.success
                                    : AppColors.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _validationResult!.message,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isTesting ? null : _testConnection,
                              child: isTesting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Test Connection'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: FilledButton(
                              onPressed: isSaving ? null : _saveAndContinue,
                              child: isSaving
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Save & Sync'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Provider Info & Limitations (below actions)
                if (caps != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  TokenGlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          caps.accountTypeDescription,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusSm,
                            ),
                            border: Border.all(color: cs.outlineVariant),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 16,
                                color: cs.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  caps.limitationNote,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
