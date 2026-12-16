import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:token_watch/core/theme/app_theme.dart';
import 'package:token_watch/presentation/router/app_router.dart';
import 'package:token_watch/presentation/providers/settings_provider.dart';

class TokenWatchApp extends ConsumerWidget {
  final GoRouter? router;

  const TokenWatchApp({super.key, this.router});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only watch themeMode — avoids full MaterialApp rebuilds when other settings change.
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'Token Watch',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router ?? AppRouter.router,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final overlayStyle =
            (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
