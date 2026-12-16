import 'package:material_ui/material_ui.dart';
import 'package:token_watch/core/constants/app_colors.dart';
import 'package:token_watch/domain/entities/data_freshness.dart';

/// Compact dot-led status badge with explanatory Tooltip so narrow screens never wrap.
class ConnectionStatusBadge extends StatelessWidget {
  final String label;
  final String tooltip;
  final Color color;
  final bool compact;

  const ConnectionStatusBadge({
    super.key,
    required this.label,
    required this.tooltip,
    required this.color,
    this.compact = false,
  });

  factory ConnectionStatusBadge.fromFreshness(
    DataFreshness freshness, {
    bool compact = false,
  }) {
    return switch (freshness) {
      DataFreshness.live => ConnectionStatusBadge(
          label: 'Live',
          tooltip: 'Live data fetched from provider API',
          color: AppColors.success,
          compact: compact,
        ),
      DataFreshness.cached => ConnectionStatusBadge(
          label: 'Cached',
          tooltip: 'Loaded from recent encrypted local cache',
          color: AppColors.info,
          compact: compact,
        ),
      DataFreshness.stale => ConnectionStatusBadge(
          label: 'Stale',
          tooltip: 'Cached data older than configured TTL',
          color: AppColors.warning,
          compact: compact,
        ),
      DataFreshness.estimated => ConnectionStatusBadge(
          label: 'Est.',
          tooltip: 'Estimated from token counts and model pricing',
          color: AppColors.warning,
          compact: compact,
        ),
      DataFreshness.unavailable => ConnectionStatusBadge(
          label: 'Limited',
          tooltip:
              'Key verified; full usage telemetry requires Admin/Org scope',
          color: const Color(0xFF78716C),
          compact: compact,
        ),
    };
  }

  factory ConnectionStatusBadge.error({
    String label = 'Error',
    bool compact = false,
  }) {
    return ConnectionStatusBadge(
      label: label,
      tooltip: 'Sync failed; tap provider to inspect error',
      color: AppColors.error,
      compact: compact,
    );
  }

  factory ConnectionStatusBadge.notConnected({bool compact = false}) {
    return ConnectionStatusBadge(
      label: 'Offline',
      tooltip: 'No credentials configured for this provider',
      color: const Color(0xFF78716C),
      compact: compact,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        label: 'Status: $label. $tooltip',
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 7 : 8,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                      fontSize: compact ? 10 : null,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
