import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:token_watch/core/theme/app_theme.dart';
import 'package:token_watch/domain/entities/activity_event.dart';
import 'package:token_watch/domain/entities/data_freshness.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/entities/settings_config.dart';
import 'package:token_watch/domain/repositories/provider_repository.dart';
import 'package:token_watch/domain/repositories/settings_repository.dart';
import 'package:token_watch/presentation/providers/engine_provider.dart';
import 'package:token_watch/presentation/screens/dashboard/dashboard_screen.dart';
import 'package:token_watch/presentation/screens/providers/providers_screen.dart';
import 'package:token_watch/presentation/screens/settings/settings_screen.dart';
import 'package:token_watch/providers/providers.dart';

class MockProviderRepository extends Mock implements ProviderRepository {}

class MockSettingsRepository extends Mock implements SettingsRepository {}

void main() {
  late MockProviderRepository mockProviderRepo;
  late MockSettingsRepository mockSettingsRepo;

  setUpAll(() {
    registerAllProviders();
    registerFallbackValue(SettingsConfig.defaultConfig());
    registerFallbackValue(ProviderSnapshot.empty(ProviderId.openai));
    registerFallbackValue(
      ActivityEvent(
        id: '1',
        providerId: ProviderId.openai,
        type: ActivityEventType.refreshSuccess,
        message: 'ok',
        timestamp: DateTime(2026),
      ),
    );
  });

  setUp(() {
    mockProviderRepo = MockProviderRepository();
    mockSettingsRepo = MockSettingsRepository();

    when(
      () => mockProviderRepo.getAllCachedSnapshots(),
    ).thenAnswer((_) async => {});
    when(
      () => mockProviderRepo.getActivityEvents(limit: any(named: 'limit')),
    ).thenAnswer((_) async => []);
    when(
      () => mockProviderRepo.getUsageHistory(
        providerId: any(named: 'providerId'),
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => []);
    when(
      () => mockSettingsRepo.getSettings(),
    ).thenAnswer((_) async => SettingsConfig.defaultConfig());
    when(() => mockSettingsRepo.saveSettings(any())).thenAnswer((_) async {});
    when(
      () => mockSettingsRepo.getAllCredentials(),
    ).thenAnswer((_) async => {});
  });

  Widget wrapWithProviders(Widget child) {
    return ProviderScope(
      overrides: [
        providerRepositoryProvider.overrideWithValue(mockProviderRepo),
        settingsRepositoryProvider.overrideWithValue(mockSettingsRepo),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: child,
      ),
    );
  }

  testWidgets(
    'DashboardScreen renders empty state when no providers connected',
    (tester) async {
      await tester.pumpWidget(wrapWithProviders(const DashboardScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Token Watch'), findsOneWidget);
      expect(find.text('Connect your first AI provider'), findsOneWidget);
      expect(find.text('Connect Provider'), findsOneWidget);
    },
  );

  testWidgets('DashboardScreen displays connected provider card', (
    tester,
  ) async {
    when(() => mockSettingsRepo.getAllCredentials()).thenAnswer(
      (_) async => {
        ProviderId.openai: {'api_key': 'sk-test-12345678'},
      },
    );
    when(() => mockProviderRepo.getAllCachedSnapshots()).thenAnswer(
      (_) async => {
        ProviderId.openai: ProviderSnapshot(
          providerId: ProviderId.openai,
          monthlyUsed: 15000,
          estimatedCost: 0.25,
          costIsEstimated: false,
          freshness: DataFreshness.cached,
          fetchedAt: DateTime.now(),
        ),
      },
    );

    await tester.pumpWidget(wrapWithProviders(const DashboardScreen()));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('OpenAI'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('OpenAI'), findsOneWidget);
    expect(find.text('15.0K'), findsAtLeastNWidgets(1));
  });

  testWidgets('ProvidersScreen lists primary providers', (tester) async {
    await tester.pumpWidget(wrapWithProviders(const ProvidersScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Providers'), findsOneWidget);
    expect(find.text('OpenAI'), findsOneWidget);
    expect(find.text('Anthropic'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Copilot'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Copilot'), findsOneWidget);
  });

  testWidgets('SettingsScreen renders sections and toggles theme', (
    tester,
  ) async {
    await tester.pumpWidget(wrapWithProviders(const SettingsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('PROVIDERS & KEYS'), findsOneWidget);

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();

    verify(() => mockSettingsRepo.saveSettings(any())).called(greaterThan(0));

    await tester.scrollUntilVisible(
      find.text('REFRESH & SYNCHRONIZATION'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('REFRESH & SYNCHRONIZATION'), findsOneWidget);
  });

  testWidgets('ProvidersScreen hides disabled providers', (tester) async {
    when(() => mockSettingsRepo.getSettings()).thenAnswer(
      (_) async => SettingsConfig.defaultConfig().copyWith(
        enabledProviders: const {
          ProviderId.openai: true,
          ProviderId.anthropic: false,
          ProviderId.google: true,
          ProviderId.copilot: false,
          ProviderId.openrouter: false,
          ProviderId.deepseek: false,
        },
      ),
    );

    await tester.pumpWidget(wrapWithProviders(const ProvidersScreen()));
    await tester.pumpAndSettle();

    expect(find.text('OpenAI'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
    expect(find.text('Anthropic'), findsNothing);
    expect(find.text('Copilot'), findsNothing);
  });
}
