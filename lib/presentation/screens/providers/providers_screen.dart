import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:token_watch/core/constants/app_colors.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/domain/engine/provider_registry.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/presentation/providers/api_keys_provider.dart';
import 'package:token_watch/presentation/providers/engine_provider.dart';
import 'package:token_watch/presentation/providers/settings_provider.dart';
import 'package:token_watch/presentation/providers/usage_provider.dart';
import 'package:token_watch/presentation/widgets/cards/provider_card.dart';
import 'package:token_watch/presentation/widgets/common/connection_status_badge.dart';
import 'package:token_watch/presentation/widgets/common/provider_icon.dart';
import 'package:token_watch/presentation/widgets/common/section_header.dart';
import 'package:token_watch/presentation/widgets/common/token_glass_card.dart';

class ProvidersScreen extends ConsumerStatefulWidget {
  const ProvidersScreen({super.key});

  @override
  ConsumerState<ProvidersScreen> createState() => _ProvidersScreenState();
}

enum _ProviderFilter { all, connected, available }

class _ProvidersScreenState extends ConsumerState<ProvidersScreen> {
  String _query = '';
  _ProviderFilter _filter = _ProviderFilter.all;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final registry = ref.watch(providerRegistryProvider);
    final apiKeysState = ref.watch(apiKeysNotifierProvider);
    final usageState = ref.watch(usageStateProvider);
    final settings = ref.watch(settingsNotifierProvider);

    final enabledProviders = ProviderId.values
        .where((id) => settings.isProviderEnabled(id))
        .toList();

    final filtered = enabledProviders.where((id) {
      if (_query.isEmpty) return true;
      return id.displayName.toLowerCase().contains(_query.toLowerCase());
    }).toList();

    final allConnected =
        filtered.where((id) => apiKeysState.isConfigured(id)).toList();
    final allAvailable =
        filtered.where((id) => !apiKeysState.isConfigured(id)).toList();

    final connected =
        _filter == _ProviderFilter.available ? <ProviderId>[] : allConnected;
    final available =
        _filter == _ProviderFilter.connected ? <ProviderId>[] : allAvailable;

    final hasAnyConfigured =
        enabledProviders.any((id) => apiKeysState.isConfigured(id));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Providers'),
        actions: [
          IconButton(
            tooltip: 'Sync all connected',
            onPressed: !hasAnyConfigured
                ? null
                : () => ref.read(usageNotifierProvider.notifier).refreshAll(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          TextField(
            decoration: InputDecoration(
              hintText: 'Search providers...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(color: cs.outline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(color: cs.primary, width: 1.5),
              ),
            ),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (final f in _ProviderFilter.values) ...[
                if (f != _ProviderFilter.all) const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _filter = f),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _filter == f
                            ? (theme.brightness == Brightness.dark
                                ? AppColors.accentDark
                                : AppColors.forestCard)
                            : cs.surfaceContainer,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _filter == f ? Colors.transparent : cs.outline,
                        ),
                      ),
                      child: Text(
                        switch (f) {
                          _ProviderFilter.all => 'All',
                          _ProviderFilter.connected =>
                            'Connected (${allConnected.length})',
                          _ProviderFilter.available => 'Available',
                        },
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: _filter == f
                              ? (theme.brightness == Brightness.dark
                                  ? AppColors.forestCard
                                  : Colors.white)
                              : cs.onSurfaceVariant,
                          fontWeight:
                              _filter == f ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (connected.isNotEmpty) ...[
            SectionHeader(
              title: 'Connected (${connected.length})',
              subtitle: 'Tap a provider to inspect metrics or manage keys',
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final id in connected) ...[
              ProviderCard(
                providerId: id,
                snapshot: usageState.snapshots[id],
                error: usageState.errors[id],
                isConfigured: true,
                isRefreshing: usageState.isRefreshing[id] ?? false,
                ttl: settings.ttl,
                monthlyBudgetUsd: settings.monthlyBudgetFor(id),
                onTap: () => context.push('/provider/${id.id}'),
                onRefresh: () => ref
                    .read(usageNotifierProvider.notifier)
                    .refreshProvider(id),
              ),
              const SizedBox(height: AppSpacing.xs),
              _ProviderCapabilityStrip(
                descriptor: registry.getDescriptor(id),
                maskedKey: apiKeysState.maskedKeyFor(id),
                isEnabled: settings.isProviderEnabled(id),
                onEdit: () => context.push('/providers/connect/${id.id}'),
                onToggle: (v) => ref
                    .read(settingsNotifierProvider.notifier)
                    .toggleProvider(id, v),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ],
          if (available.isNotEmpty) ...[
            const SectionHeader(
              title: 'Available to Connect',
              subtitle: 'Select a provider to configure API credentials',
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final id in available) ...[
              _AvailableProviderTile(
                providerId: id,
                descriptor: registry.getDescriptor(id),
                onConnect: () => context.push('/providers/connect/${id.id}'),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
          if (enabledProviders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Column(
                children: [
                  Text(
                    'All providers are currently disabled in Settings.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton(
                    onPressed: () => context.go('/settings'),
                    child: const Text('Enable in Settings'),
                  ),
                ],
              ),
            )
          else if (connected.isEmpty && available.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Center(
                child: Text(
                  'No providers match "$_query"',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProviderCapabilityStrip extends StatelessWidget {
  final ProviderDescriptor? descriptor;
  final String? maskedKey;
  final bool isEnabled;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;

  const _ProviderCapabilityStrip({
    required this.descriptor,
    required this.maskedKey,
    required this.isEnabled,
    required this.onEdit,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              maskedKey ?? 'Configured',
              style: theme.textTheme.labelSmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: onEdit,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('Credentials'),
          ),
          Switch.adaptive(value: isEnabled, onChanged: onToggle),
        ],
      ),
    );
  }
}

class _AvailableProviderTile extends StatelessWidget {
  final ProviderId providerId;
  final ProviderDescriptor? descriptor;
  final VoidCallback onConnect;

  const _AvailableProviderTile({
    required this.providerId,
    required this.descriptor,
    required this.onConnect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final caps = descriptor?.capabilities;

    return TokenGlassCard(
      onTap: onConnect,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProviderIcon(providerId: providerId, radius: 18),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      providerId.displayName,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    ConnectionStatusBadge.notConnected(),
                  ],
                ),
              ),
              FilledButton(
                onPressed: onConnect,
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                child: const Text('Connect'),
              ),
            ],
          ),
          if (caps != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              caps.accountTypeDescription,
              style: theme.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (caps.supportsTokenUsage)
                  const _CapabilityChip(label: 'Tokens'),
                if (caps.supportsCostReporting)
                  const _CapabilityChip(label: 'Cost'),
                if (caps.supportsModelBreakdown)
                  const _CapabilityChip(label: 'Models'),
                if (caps.supportsQuotaLimits)
                  const _CapabilityChip(label: 'Quotas'),
                if (!caps.supportsTokenUsage && !caps.supportsQuotaLimits)
                  const _CapabilityChip(label: 'Key Verification'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CapabilityChip extends StatelessWidget {
  final String label;
  const _CapabilityChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
      ),
    );
  }
}
