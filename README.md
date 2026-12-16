# Token Watch

![Flutter](https://img.shields.io/badge/Flutter-3.x-blue.svg)
![Dart](https://img.shields.io/badge/Dart-3.x-blue.svg)
![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS-green.svg)
![License](https://img.shields.io/badge/License-MIT-yellow.svg)

A cross-platform **AI Usage Observability** mobile application built with Flutter and Dart. Token Watch provides a centralized workspace for monitoring AI provider connections, token consumption, costs, rate limits, and historical usage trends.

---

## Features

- **4-Tab Workspace** — Overview, Analytics, Providers, and Settings via `StatefulShellRoute.indexedStack`
- **Multi-Provider Support** — Extensible `ProviderAdapter` + `ProviderRegistry` supporting OpenAI, Anthropic, Google Gemini, GitHub Copilot, OpenRouter, and DeepSeek
- **Spend Telemetry & Monthly Budgets** — Monthly Spend Telemetry summary, per-provider USD budgets, and authoritative vs estimated spend qualification
- **Transparent Capabilities** — Explicitly distinguishes `Live`, `Cached`, `Stale`, `Estimated`, and `Limited/Unavailable` metrics without fabricating usage or limits
- **Fetch Pipeline & Auto-Refresh** — Strategy pipeline (`ApiStrategy` → `FallbackStrategy`) with request deduplication, timeouts, 429 retry/backoff, and configurable auto-refresh intervals (1, 5, 15, 30 min)
- **Historical Analytics & Export** — Real persisted usage history with Today / 7D / 30D / 90D / Custom date filtering, `fl_chart` visualizations, anomaly detection, and CSV/JSON export
- **Encrypted Credential & Local Storage** — Platform-native `flutter_secure_storage` (iOS Keychain / Android EncryptedSharedPreferences) for API keys + AES-256 encrypted Hive boxes (`HiveAesCipher`), masked key display, error-message token redaction, and live connection verification
- **Usage Alerts** — Configurable threshold alerts (default 85%) with per-provider toggles, cooldowns, and activity feed logging
- **Light & Dark Design System** — Deliberately crafted light and dark themes with System/Light/Dark override

---

## Provider Integration Status & Capabilities

| Provider | Endpoint(s) | Supported Metrics | Credential & Permission Notes |
|---|---|---|---|
| **OpenAI** | `/v1/organization/usage/completions`, `/v1/organization/costs`, `/v1/models` | Input/output/cached tokens, requests, model breakdown, authoritative USD costs | Full usage & cost reporting requires an **Organization Admin key** (`sk-admin-...`). Standard project keys verify connection only. ChatGPT Plus/Pro consumer plans are not exposed by the API. |
| **Anthropic** | `/v1/organizations/usage_report/messages`, `/v1/organizations/cost_report`, `/v1/models` | Uncached/cached input tokens, output tokens, model breakdown, authoritative USD costs | Full usage & cost reporting requires an **Anthropic Admin API key** (`sk-ant-admin-...`). Standard API keys verify connection only. |
| **Google Gemini** | `/v1beta/models` | Key verification & accessible model count | Google AI Studio (`generativelanguage.googleapis.com`) does not expose token usage or billing endpoints. Vertex AI usage/billing must be viewed in Google Cloud Console. |
| **GitHub Copilot** | `/user`, `/orgs/{org}/copilot/billing` | Token verification, organization Copilot active/total seat counts | Organization billing requires a GitHub PAT with `manage_billing:copilot` scope and an Organization slug. Individual Copilot subscription usage is not exposed by the public REST API. |
| **OpenRouter** | `/api/v1/key`, `/api/v1/credits` | Live daily/weekly/monthly USD spend, key credit limit & remaining account balance | Standard OpenRouter API key (`sk-or-...`); no admin role required. |
| **DeepSeek** | `/user/balance` | Live account credit balance (total, topped-up, granted) & availability | Standard DeepSeek API key (`sk-...`). Per-day token breakdowns are shown in the DeepSeek Platform console. |

---

## Architecture

Token Watch follows **Clean Architecture**:

- **Presentation (`lib/presentation/`)**: Screens (`Overview`, `Analytics`, `Providers`, `ConnectProvider`, `ProviderDetail`, `Settings`, `Onboarding`), reusable widgets, `GoRouter` navigation, and Riverpod `StateNotifier`s.
- **Domain (`lib/domain/`)**: Immutable entities (`ProviderSnapshot`, `SettingsConfig`, `ActivityEvent`, `ProviderCapabilities`, `DataFreshness`), repository contracts (`ProviderRepository`, `SettingsRepository`), `ProviderRegistry`, `FetchPipeline`, `FetchOrchestrator`, `ProviderEngine`, `AnalyticsService`, and `AlertService`.
- **Data (`lib/data/`)**: `HiveDatasource` (snapshots, history, settings, activity events with schema migration), `SecureStorageDatasource` (Keychain/Keystore), `ProviderRepositoryImpl`, `SettingsRepositoryImpl`, and typed `AppException` hierarchy.
- **Providers (`lib/providers/`)**: Independent provider adapters (`OpenAIProvider`, `AnthropicProvider`, `GoogleProvider`, `CopilotProvider`) and shared `ProviderHttpHelper`.

---

## Getting Started

### Prerequisites

- Flutter SDK **3.x** (stable)
- Dart SDK **3.x**
- Android SDK / Xcode (macOS for iOS builds)

### Installation

```bash
flutter pub get
flutter run
```

### Verification & Builds

```bash
# Format check
dart format --output=none --set-exit-if-changed lib/ test/

# Static analysis
flutter analyze

# Automated tests
flutter test

# Android release APK / App Bundle
flutter build apk --release
flutter build appbundle --release

# iOS release (macOS only)
flutter build ios --release --no-codesign
```

---

## Known Limitations

- **OS Background Sync**: Auto-refresh runs on a configurable timer while the app is active in the foreground; OS-level background fetch (WorkManager / BGTaskScheduler) is not yet integrated.
- **Local Push Notifications**: Threshold and error alerts appear in-app (Overview alert banner, notification badge, and activity feed) rather than OS-level push notifications.
- **Provider API Scope**: Consumer subscriptions (ChatGPT Plus/Pro, Claude Pro, Gemini Advanced, individual GitHub Copilot) do not provide official public usage APIs.

---

## License

[MIT License](LICENSE)
