import 'package:material_ui/material_ui.dart';
import 'package:token_watch/core/constants/app_colors.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/core/utils/date_utils.dart';

/// Compact telemetry status strip showing sync cadence, last sync, and alerts.
class QuickRefreshStatusBar extends StatelessWidget {
  final DateTime? lastSync;
  final bool autoRefreshEnabled;
  final int refreshIntervalMinutes;
  final int alertCount;
  final VoidCallback? onTapAlerts;

  const QuickRefreshStatusBar({
    super.key,
    required this.lastSync,
    required this.autoRefreshEnabled,
    required this.refreshIntervalMinutes,
    required this.alertCount,
    this.onTapAlerts,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final syncLabel = lastSync != null
        ? 'Synced ${TokenDateUtils.formatRelative(lastSync!)}'
        : 'Not synced yet';
    final cadenceLabel =
        autoRefreshEnabled ? 'Auto ${refreshIntervalMinutes}m' : 'Manual';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.outline, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: lastSync != null ? AppColors.success : cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$syncLabel • $cadenceLabel',
              style: theme.textTheme.labelSmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (alertCount > 0)
            GestureDetector(
              onTap: onTapAlerts,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$alertCount ${alertCount == 1 ? 'alert' : 'alerts'}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
