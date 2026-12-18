import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/data/datasources/local/notification_service.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/settings_config.dart';
import 'package:token_watch/presentation/providers/analytics_provider.dart';
import 'package:token_watch/presentation/providers/api_keys_provider.dart';
import 'package:token_watch/presentation/providers/settings_provider.dart';
import 'package:token_watch/presentation/providers/usage_provider.dart';
import 'package:token_watch/presentation/widgets/common/provider_icon.dart';
import 'package:token_watch/presentation/widgets/common/settings_section.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsNotifierProvider);
    final settingsNotifier = ref.read(settingsNotifierProvider.notifier);
    final apiKeysState = ref.watch(apiKeysNotifierProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          // Appearance
          SettingsSection(
            title: 'Appearance',
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Theme', style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerLow,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(
                          color: theme.colorScheme.outline,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          for (final entry in const [
                            (
                              ThemeMode.system,
                              'System',
                              Icons.brightness_auto_outlined
                            ),
                            (
                              ThemeMode.light,
                              'Light',
                              Icons.light_mode_outlined
                            ),
                            (ThemeMode.dark, 'Dark', Icons.dark_mode_outlined),
                          ])
                            Expanded(
                              child: Tooltip(
                                message: '${entry.$2} theme',
                                child: GestureDetector(
                                  onTap: () =>
                                      settingsNotifier.setThemeMode(entry.$1),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: settings.themeMode == entry.$1
                                          ? LinearGradient(
                                              colors: [
                                                theme.colorScheme.primary,
                                                theme.colorScheme.secondary,
                                              ],
                                            )
                                          : null,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          entry.$3,
                                          size: 15,
                                          color: settings.themeMode == entry.$1
                                              ? theme.colorScheme.onPrimary
                                              : theme
                                                  .colorScheme.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              entry.$2,
                                              style: theme.textTheme.labelMedium
                                                  ?.copyWith(
                                                color: settings.themeMode ==
                                                        entry.$1
                                                    ? theme
                                                        .colorScheme.onPrimary
                                                    : theme.colorScheme
                                                        .onSurfaceVariant,
                                                fontWeight:
                                                    settings.themeMode ==
                                                            entry.$1
                                                        ? FontWeight.w600
                                                        : FontWeight.w500,
                                              ),
                                              maxLines: 1,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.payments_outlined),
                title: const Text('Currency'),
                subtitle: Text('Spend caps (${settings.preferredCurrency})'),
                trailing: DropdownButton<String>(
                  value: settings.preferredCurrency,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                    DropdownMenuItem(value: 'EUR', child: Text('EUR (€)')),
                    DropdownMenuItem(value: 'GBP', child: Text('GBP (£)')),
                    DropdownMenuItem(value: 'INR', child: Text('INR (₹)')),
                    DropdownMenuItem(value: 'CNY', child: Text('CNY (¥)')),
                    DropdownMenuItem(value: 'JPY', child: Text('JPY (¥)')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      settingsNotifier.setPreferredCurrency(v);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Providers & Keys
          SettingsSection(
            title: 'Providers & Keys',
            children: [
              for (final id in ProviderId.values)
                Builder(
                  builder: (context) {
                    final isEnabled = settings.isProviderEnabled(id);
                    final isConfigured = apiKeysState.isConfigured(id);
                    final masked = apiKeysState.maskedKeyFor(id);
                    return ListTile(
                      leading: ProviderIcon(providerId: id, radius: 16),
                      title: Text(
                        id.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        !isEnabled
                            ? 'Hidden'
                            : (isConfigured
                                ? (masked ?? 'Configured')
                                : 'No API key'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: isConfigured
                                ? 'Edit ${id.displayName} API key'
                                : 'Add ${id.displayName} API key',
                            onPressed: () =>
                                context.push('/providers/connect/${id.id}'),
                            icon: Icon(
                              isConfigured
                                  ? Icons.vpn_key_rounded
                                  : Icons.vpn_key_outlined,
                              size: 20,
                            ),
                          ),
                          Switch(
                            value: isEnabled,
                            onChanged: (v) =>
                                settingsNotifier.toggleProvider(id, v),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Refresh & Synchronization
          SettingsSection(
            title: 'Refresh & Synchronization',
            children: [
              SwitchListTile.adaptive(
                title: const Text('Auto-Refresh'),
                subtitle: const Text('Periodically sync while app is active'),
                value: settings.autoRefreshEnabled,
                onChanged: settingsNotifier.setAutoRefresh,
              ),
              ListTile(
                title: const Text('Refresh Interval'),
                subtitle: Text('${settings.refreshInterval.inMinutes} minutes'),
                trailing: const Icon(Icons.chevron_right_rounded),
                enabled: settings.autoRefreshEnabled,
                onTap: () => _showRefreshIntervalDialog(
                  context,
                  settingsNotifier,
                  settings,
                ),
              ),
              ListTile(
                title: const Text('Sync Now'),
                subtitle: const Text(
                  'Fetch latest data from connected providers',
                ),
                trailing: const Icon(Icons.sync_rounded),
                onTap: () async {
                  await ref.read(usageNotifierProvider.notifier).refreshAll();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Synchronization complete')),
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Notifications
          SettingsSection(
            title: 'Notifications & Alerts',
            children: [
              SwitchListTile.adaptive(
                title: const Text('Usage Alerts'),
                subtitle: const Text('Alert when providers approach limits'),
                value: settings.notificationsEnabled,
                onChanged: (enabled) async {
                  if (!enabled) {
                    await settingsNotifier.setNotifications(false);
                    return;
                  }
                  final granted = await NotificationService.requestPermission();
                  if (!context.mounted) return;
                  if (granted) {
                    await settingsNotifier.setNotifications(true);
                  } else {
                    await settingsNotifier.setNotifications(false);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Enable notification permission in Android Settings.',
                        ),
                        action: SnackBarAction(
                          label: 'Open',
                          onPressed:
                              NotificationService.openNotificationSettings,
                        ),
                      ),
                    );
                  }
                },
              ),
              if (settings.notificationsEnabled) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Alert Threshold',
                            style: theme.textTheme.bodyMedium,
                          ),
                          Text(
                            '${(settings.alertThreshold * 100).round()}%',
                            style: theme.textTheme.labelLarge,
                          ),
                        ],
                      ),
                      Slider(
                        value: settings.alertThreshold,
                        min: 0.5,
                        max: 1.0,
                        divisions: 10,
                        label: '${(settings.alertThreshold * 100).round()}%',
                        onChanged: settingsNotifier.setAlertThreshold,
                      ),
                    ],
                  ),
                ),
                for (final id in ProviderId.values)
                  SwitchListTile.adaptive(
                    dense: true,
                    title: Text('${id.displayName} Alerts'),
                    value: settings.perProviderAlerts[id] ?? true,
                    onChanged: (v) =>
                        settingsNotifier.toggleProviderAlert(id, v),
                  ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Data Management
          SettingsSection(
            title: 'Data Management',
            children: [
              ListTile(
                title: const Text('Historical Retention'),
                subtitle: Text(
                  'Keep records for ${settings.retentionDays} days',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () =>
                    _showRetentionDialog(context, settingsNotifier, settings),
              ),
              ListTile(
                title: const Text('Export Usage History (CSV)'),
                subtitle: const Text('Copy historical usage records'),
                trailing: const Icon(Icons.copy_rounded),
                onTap: () async {
                  final csv = await ref
                      .read(analyticsNotifierProvider.notifier)
                      .exportCsv();
                  await Clipboard.setData(ClipboardData(text: csv));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Usage CSV copied')),
                    );
                  }
                },
              ),
              ListTile(
                title: const Text('Backup Settings (JSON)'),
                subtitle: const Text('Copy non-secret settings configuration'),
                trailing: const Icon(Icons.copy_rounded),
                onTap: () async {
                  final json = settingsNotifier.exportSettingsJson();
                  await Clipboard.setData(ClipboardData(text: json));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Settings JSON copied')),
                    );
                  }
                },
              ),
              ListTile(
                title: const Text('Clear Snapshot Cache'),
                subtitle: const Text('Remove cached provider snapshots'),
                trailing: const Icon(Icons.delete_sweep_outlined),
                onTap: () => _confirmAction(
                  context,
                  title: 'Clear Snapshot Cache?',
                  message:
                      'Cached snapshots will be removed. Your API keys and settings will remain intact.',
                  onConfirm: () =>
                      ref.read(usageNotifierProvider.notifier).clearCache(),
                ),
              ),
              ListTile(
                title: Text(
                  'Clear Usage History',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                subtitle: const Text(
                  'Delete all stored historical usage records',
                ),
                trailing: Icon(
                  Icons.delete_outline_rounded,
                  color: theme.colorScheme.error,
                ),
                onTap: () => _confirmAction(
                  context,
                  title: 'Clear Usage History?',
                  message:
                      'All locally stored historical usage records and activity logs will be permanently deleted.',
                  onConfirm: () => ref
                      .read(usageNotifierProvider.notifier)
                      .clearUsageHistory(),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Security
          SettingsSection(
            title: 'Security',
            children: [
              ListTile(
                title: const Text('Manage Provider Credentials'),
                subtitle: const Text(
                  'Encrypted in iOS Keychain / Android Keystore',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.go('/providers'),
              ),
              const ListTile(
                title: Text('Privacy & Local Storage'),
                subtitle: Text(
                  'Token Watch sends no telemetry and communicates only with official AI provider APIs.',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // About
          SettingsSection(
            title: 'About',
            children: [
              ListTile(
                title: const Text('View Onboarding'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/onboarding'),
              ),
              ListTile(
                title: const Text('Open-Source Licenses'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Token Watch',
                  applicationVersion: '0.1.0+1',
                ),
              ),
              const ListTile(
                title: Text('Token Watch'),
                subtitle: Text('Version 0.1.0+1 • AI Usage Observability'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Future<void> _showRefreshIntervalDialog(
    BuildContext context,
    SettingsNotifier notifier,
    SettingsConfig current,
  ) async {
    const options = [1, 5, 15, 30];
    final selected = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Refresh Interval'),
        children: [
          for (final mins in options)
            ListTile(
              title: Text('$mins minutes'),
              trailing: current.refreshInterval.inMinutes == mins
                  ? Icon(Icons.check_rounded,
                      color: Theme.of(ctx).colorScheme.primary)
                  : null,
              onTap: () => Navigator.pop(ctx, mins),
            ),
        ],
      ),
    );
    if (selected != null) {
      await notifier.setRefreshInterval(Duration(minutes: selected));
    }
  }

  Future<void> _showRetentionDialog(
    BuildContext context,
    SettingsNotifier notifier,
    SettingsConfig current,
  ) async {
    const options = [30, 90, 180, 365];
    final selected = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Historical Retention'),
        children: [
          for (final days in options)
            ListTile(
              title: Text('$days days'),
              trailing: current.retentionDays == days
                  ? Icon(Icons.check_rounded,
                      color: Theme.of(ctx).colorScheme.primary)
                  : null,
              onTap: () => Navigator.pop(ctx, days),
            ),
        ],
      ),
    );
    if (selected != null) {
      await notifier.setRetentionDays(selected);
    }
  }

  Future<void> _confirmAction(
    BuildContext context, {
    required String title,
    required String message,
    required Future<void> Function() onConfirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await onConfirm();
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Done')));
      }
    }
  }
}
