import 'package:material_ui/material_ui.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/presentation/widgets/common/token_glass_card.dart';

class TokenLoadingWidget extends StatefulWidget {
  final bool isFullPage;
  final int skeletonCount;

  const TokenLoadingWidget({
    super.key,
    this.isFullPage = false,
    this.skeletonCount = 3,
  });

  @override
  State<TokenLoadingWidget> createState() => _TokenLoadingWidgetState();
}

class _TokenLoadingWidgetState extends State<TokenLoadingWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isFullPage) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final base = cs.surfaceContainerHighest;
        final opacity = 0.35 + (_controller.value * 0.35);
        final fill = base.withValues(alpha: opacity);

        return ListView.separated(
          padding: AppSpacing.pagePadding,
          itemCount: widget.skeletonCount,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (_, __) => TokenGlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      width: 120,
                      height: 16,
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 60,
                      height: 22,
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: 180,
                  height: 24,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  width: double.infinity,
                  height: 6,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
