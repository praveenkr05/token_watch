import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/presentation/providers/settings_provider.dart';
import 'package:token_watch/presentation/widgets/common/provider_icon.dart';
import 'package:token_watch/presentation/widgets/common/token_glass_card.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _page = 0;

  static const _pages = [
    _OnboardingStep(
      icon: Icons.insights_rounded,
      title: 'Unified AI Observability',
      description:
          'Monitor token consumption, API costs, and rate limits across OpenAI, Anthropic, Google Gemini, GitHub Copilot, OpenRouter, and DeepSeek in one calm workspace.',
    ),
    _OnboardingStep(
      icon: Icons.verified_user_outlined,
      title: 'Local-Only Encrypted Storage',
      description:
          'Your API keys never leave your device except when querying official provider endpoints. Credentials are stored in iOS Keychain or Android Keystore.',
    ),
    _OnboardingStep(
      icon: Icons.fact_check_outlined,
      title: 'Transparent & Accurate',
      description:
          'Token Watch never fabricates usage or limits. Where a provider restricts metrics to Admin or Organization keys, we show exact capability status.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _complete({String? route}) async {
    await ref
        .read(settingsNotifierProvider.notifier)
        .setHasCompletedOnboarding(true);
    if (!mounted) return;
    context.go(route ?? '/overview');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.token_rounded, color: cs.primary, size: 22),
                      const SizedBox(width: 8),
                      Text('Token Watch', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  TextButton(
                    onPressed: () => _complete(),
                    child: const Text('Skip'),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: (idx) => setState(() => _page = idx),
                  itemBuilder: (context, index) {
                    final step = _pages[index];
                    return Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: cs.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: cs.primary.withValues(alpha: 0.3),
                                ),
                              ),
                              child:
                                  Icon(step.icon, size: 34, color: cs.primary),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            Text(
                              step.title,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              step.description,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            if (index == 0) ...[
                              const SizedBox(height: AppSpacing.xl),
                              const TokenGlassCard(
                                padding: EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    ProviderIcon(
                                      providerId: ProviderId.openai,
                                      radius: 14,
                                    ),
                                    ProviderIcon(
                                      providerId: ProviderId.anthropic,
                                      radius: 14,
                                    ),
                                    ProviderIcon(
                                      providerId: ProviderId.google,
                                      radius: 14,
                                    ),
                                    ProviderIcon(
                                      providerId: ProviderId.copilot,
                                      radius: 14,
                                    ),
                                    ProviderIcon(
                                      providerId: ProviderId.openrouter,
                                      radius: 14,
                                    ),
                                    ProviderIcon(
                                      providerId: ProviderId.deepseek,
                                      radius: 14,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_pages.length, (i) {
                  final active = i == _page;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active ? cs.primary : cs.outline,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: _page < _pages.length - 1
                    ? FilledButton(
                        onPressed: () {
                          _pageController.nextPage(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                          );
                        },
                        child: const Text('Continue'),
                      )
                    : FilledButton.icon(
                        onPressed: () => _complete(route: '/providers'),
                        icon: const Icon(Icons.add_link_rounded),
                        label: const Text('Connect Your First Provider'),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingStep {
  final IconData icon;
  final String title;
  final String description;

  const _OnboardingStep({
    required this.icon,
    required this.title,
    required this.description,
  });
}
