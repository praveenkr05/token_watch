# Token Watch

![Flutter](https://img.shields.io/badge/Flutter-3.50-blue.svg)
![Dart](https://img.shields.io/badge/Dart-3.14-blue.svg)
![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS-green.svg)
![License](https://img.shields.io/badge/License-MIT-yellow.svg)

A cross-platform **AI Usage Observability** mobile application built with Flutter and Dart. Token Watch provides a centralized workspace for monitoring AI provider connections, token consumption, provider-reported billing, quota limits, and historical usage trends without fabricating data or estimating costs from hardcoded token rates.

---

## Screenshots

> Note: Screenshots below were captured using mocked telemetry data to demonstrate populated charts, budgets, and multi-provider cards.

| Overview (Dark) | Overview (Light) | Analytics (Dark) |
|---|---|---|
| ![Overview Dark](docs/screenshots/overview_dark.png) | ![Overview Light](docs/screenshots/overview_light.png) | ![Analytics Dark](docs/screenshots/analytics_dark.png) |

| Analytics (Light) | Providers (Dark) | Settings (Dark) |
|---|---|---|
| ![Analytics Light](docs/screenshots/analytics_light.png) | ![Providers Dark](docs/screenshots/providers_dark.png) | ![Settings Dark](docs/screenshots/settings_dark.png) |

---

## Features

- **4-Tab Workspace** — Overview, Analytics, Providers, and Settings via `StatefulShellRoute.indexedStack`, plus first-launch onboarding
- **10 Built-In Providers (Manifest-Driven)** — Extensible `ProviderAdapter` + `kProviderManifest` + `ProviderRegistry` supporting OpenAI, Anthropic, Google Gemini, GitHub Copilot, OpenRouter, DeepSeek, xAI, Moonshot, z.ai, and Chutes
- **Provider-Reported Telemetry Only** — Zero local pricing estimation; displays only authoritative usage, balances, and billing returned by each provider API (`Live`, `Cached`, `Stale`, `Unavailable`)
- **Adaptive Budgets & Multi-Currency** — Monthly spend caps in configurable currencies (`USD`, `EUR`, `GBP`, `INR`, `CNY`, `JPY`) for pay-as-you-go providers, and percentage quota alert thresholds for fixed-plan providers (`Copilot`, `z.ai`, `Chutes`)
- **Fetch Pipeline & Auto-Refresh** — `ApiStrategy` -> `FallbackStrategy` with in-flight deduplication, timeouts, HTTP 429 retry/backoff, configurable refresh intervals (1, 5, 15, 30 min), and a Quick Refresh status bar
- **Historical Analytics & Export** — Persisted usage history with `1D` / `7D` / `30D` / `90D` / Custom date filtering, `fl_chart` trend/bar charts, Usage Velocity stats, spike detection, and CSV/JSON export
- **Encrypted Storage** — `flutter_secure_storage` (Android Keystore / iOS Keychain with direct per-key fallback) for credentials + AES-256 encrypted Hive boxes (`HiveAesCipher`), masked key previews, and token redaction
- **OS Notifications & Alerts** — Runtime `POST_NOTIFICATIONS` permission flow on Android 13+, native `token_watch_alerts` notification channel, configurable alert thresholds (default 85%), and per-provider enable/disable toggles in Settings
- **Midnight Plum & Iris Design System** — Polished Light & Dark themes with theme-adaptive branding and `System` / `Light` / `Dark` override

---

## Provider Integration Status & Capabilities

| Provider | Endpoint(s) | Supported Metrics | Credential & Permission Notes |
|---|---|---|---|
| **OpenAI** | `/v1/organization/usage/completions`, `/v1/organization/costs`, `/v1/models` | Input/output/cached tokens, requests, model breakdown, authoritative costs | Full usage & cost reporting requires an **Organization Admin key** (`sk-admin-...`). Standard keys verify connection & model count. |
| **Anthropic** | `/v1/organizations/usage_report/messages`, `/v1/organizations/cost_report`, `/v1/models` | Uncached/cached input tokens, output tokens, model breakdown, authoritative costs | Full usage & cost reporting requires an **Anthropic Admin API key** (`sk-ant-admin-...`). Standard keys verify connection & model count. |
| **Google Gemini** | `/v1beta/models` | Key verification & accessible model count | Google AI Studio (`generativelanguage.googleapis.com`) does not expose token usage or billing endpoints. |
| **GitHub Copilot** | `/user`, `/orgs/{org}/copilot/billing` | Token verification, organization active/total seat counts | Organization billing requires a GitHub PAT with `manage_billing:copilot` scope and an Org slug. Fixed-plan (`%` threshold). |
| **OpenRouter** | `/api/v1/key`, `/api/v1/credits`, `/api/v1/activity` | Daily/monthly USD spend, credit limits, free-tier daily requests (`used/limit/remaining`), 30-day tokens & models (Management key) | Standard keys (`sk-or-v1-...`) return spend, credit balances, and daily free-model request quotas; `/activity` token history requires a **Management key** (`403` otherwise). |
| **DeepSeek** | `/user/balance` | Live account credit balance (total, topped-up, granted) & availability | Standard DeepSeek API key (`sk-...`). |
| **xAI** | `/v1/billing/teams/{team_id}/prepaid/balance`, `/usage` | Team prepaid USD credit balance & month-to-date USD spend | Requires an xAI **Management API key** and **Team ID**. |
| **Moonshot** | `/v1/users/me/balance` | Available, cash, and voucher balance (Global `.ai` USD / China `.cn` CNY) | Standard Moonshot API key (`sk-...`) with optional `region` (`international` or `china`). |
| **z.ai** | `/api/monitor/usage/quota/limit` | Token/plan quota usage, percentage, remaining quota, reset timestamp | Supports Global (`api.z.ai`) and BigModel CN (`open.bigmodel.cn`). Fixed-plan (`%` threshold). |
| **Chutes** | `/users/me/quotas`, `/users/me/subscription_usage` | Subscription plan, quota usage, limit, and remaining quota | Standard Chutes API key (`cpk_...`). Fixed-plan (`%` threshold). |

---

## Architecture

Token Watch follows **Clean Architecture**:

- **Presentation (`lib/presentation/`)**: Screens (`Overview`, `Analytics`, `Providers`, `ConnectProvider`, `ProviderDetail`, `Settings`, `Onboarding`), reusable widgets (`TokenWatchLogo`, `QuickRefreshStatusBar`, `TokenSpendVelocityCard`, `ProviderCard`), `GoRouter` navigation, and Riverpod `StateNotifier`s.
- **Domain (`lib/domain/`)**: Immutable entities (`ProviderSnapshot`, `SettingsConfig`, `ActivityEvent`, `ProviderCapabilities`, `DataFreshness`), repository contracts (`ProviderRepository`, `SettingsRepository`), `ProviderRegistry`, `FetchPipeline`, `FetchOrchestrator`, `ProviderEngine`, `AnalyticsService`, and `AlertService`.
- **Data (`lib/data/`)**: `HiveDatasource` (encrypted snapshots, history, settings, activity events), `SecureStorageDatasource` (Keystore/Keychain with per-key fallback), `NotificationService` (Android `MethodChannel`), repositories, and typed `AppException` hierarchy.
- **Providers (`lib/providers/`)**: Self-contained provider adapters declared via `ProviderManifestEntry` in `provider_manifest.dart` and shared `ProviderHttpHelper`.

---

## Getting Started

### Prerequisites

- Flutter SDK **3.50+** (stable)
- Dart SDK **3.14+**
- Android SDK (primary active target; iOS build steps in CI are currently deferred)

### Installation

```bash
flutter pub get
flutter run
```

### Verification & Builds

```bash
# Format check
dart format --output=none --set-exit-if-changed lib/ test/

# Static analysis (must have 0 issues; uses package:material_ui/material_ui.dart)
flutter analyze

# Automated tests
flutter test

# Android debug / release APK & App Bundle
flutter build apk --debug
flutter build apk --release
flutter build appbundle --release
```

---

## Adding a Provider

1. Create `lib/providers/<name>_provider.dart` extending `ProviderAdapter` with its `ProviderCapabilities` (including `isFixedPlan` and `credentialFields`) and `ProviderDescriptor`.
2. Add the provider enum entry and brand metadata in `lib/domain/entities/provider_id.dart` and its vector logo painter in `lib/presentation/widgets/common/provider_icon.dart`.
3. Append a `ProviderManifestEntry` to `kProviderManifest` in `lib/providers/provider_manifest.dart`.

---

## Known Limitations

- **OS Background Sync**: Auto-refresh runs on a configurable timer while the app is active in the foreground; OS background work scheduling (WorkManager / BGTaskScheduler) is not yet implemented.
- **iOS Target Deferred**: Active deployment and CI verification currently target Android; iOS build/signing workflows are disabled until needed.
- **Provider API Scope**: Providers restrict historical token breakdowns by key tier (e.g., OpenAI/Anthropic Admin keys, OpenRouter Management keys) or omit consumer subscription metrics (`ChatGPT Plus`, `Claude Pro`, `Gemini Advanced`, individual GitHub Copilot).

---

## License

[MIT License](LICENSE)
