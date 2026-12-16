import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:token_watch/presentation/screens/analytics/analytics_screen.dart';
import 'package:token_watch/presentation/screens/dashboard/dashboard_screen.dart';
import 'package:token_watch/presentation/screens/onboarding/onboarding_screen.dart';
import 'package:token_watch/presentation/screens/provider_detail/provider_detail_screen.dart';
import 'package:token_watch/presentation/screens/providers/connect_provider_screen.dart';
import 'package:token_watch/presentation/screens/providers/providers_screen.dart';
import 'package:token_watch/presentation/screens/settings/api_key_management_screen.dart';
import 'package:token_watch/presentation/screens/settings/settings_screen.dart';
import 'package:token_watch/presentation/widgets/common/app_backdrop.dart';

/// Root navigation shell with a Floating Liquid Glass Pill Dock.
class AppShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final current = navigationShell.currentIndex;

    return AppBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: navigationShell,
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.07),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    height: 62,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: isDark
                          ? cs.surfaceContainer.withValues(alpha: 0.78)
                          : Colors.white.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.white.withValues(alpha: 0.95),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        _GlassTabItem(
                          icon: Icons.home_outlined,
                          activeIcon: Icons.home_rounded,
                          label: 'Overview',
                          selected: current == 0,
                          onTap: () => navigationShell.goBranch(0,
                              initialLocation: current == 0),
                        ),
                        _GlassTabItem(
                          icon: Icons.bar_chart_outlined,
                          activeIcon: Icons.bar_chart_rounded,
                          label: 'Analytics',
                          selected: current == 1,
                          onTap: () => navigationShell.goBranch(1,
                              initialLocation: current == 1),
                        ),
                        _GlassTabItem(
                          icon: Icons.hub_outlined,
                          activeIcon: Icons.hub_rounded,
                          label: 'Providers',
                          selected: current == 2,
                          onTap: () => navigationShell.goBranch(2,
                              initialLocation: current == 2),
                        ),
                        _GlassTabItem(
                          icon: Icons.settings_outlined,
                          activeIcon: Icons.settings_rounded,
                          label: 'Settings',
                          selected: current == 3,
                          onTap: () => navigationShell.goBranch(3,
                              initialLocation: current == 3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassTabItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _GlassTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final color = selected ? cs.primary : cs.onSurfaceVariant;

    return Expanded(
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? cs.primary.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: selected ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutBack,
                  child: Icon(selected ? activeIcon : icon,
                      size: 21, color: color),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10.5,
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AppRouter {
  AppRouter._();

  static final GlobalKey<NavigatorState> _rootNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'root');

  static final GoRouter _router = createRouter();

  static GoRouter createRouter({String initialLocation = '/overview'}) {
    return GoRouter(
      navigatorKey: _rootNavigatorKey,
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: '/dashboard',
          redirect: (_, __) => '/overview',
        ),
        GoRoute(
          path: '/onboarding',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (c, s) => const AppBackdrop(child: OnboardingScreen()),
        ),
        GoRoute(
          path: '/provider/:id',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (c, s) {
            final id = s.pathParameters['id'] ?? 'openai';
            return AppBackdrop(
                child: ProviderDetailScreen(providerIdString: id));
          },
        ),
        GoRoute(
          path: '/providers/connect/:id',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (c, s) {
            final id = s.pathParameters['id'] ?? 'openai';
            return AppBackdrop(
                child: ConnectProviderScreen(providerIdString: id));
          },
        ),
        GoRoute(
          path: '/settings/api-keys',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (c, s) => const AppBackdrop(child: ApiKeyManagementScreen()),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return AppShell(navigationShell: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/overview',
                  builder: (c, s) => const DashboardScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/analytics',
                  builder: (c, s) => const AnalyticsScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/providers',
                  builder: (c, s) => const ProvidersScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/settings',
                  builder: (c, s) => const SettingsScreen(),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static GoRouter get router => _router;
}
