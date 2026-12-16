import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:token_watch/data/datasources/local/hive_datasource.dart';
import 'package:token_watch/presentation/providers/engine_provider.dart';
import 'package:token_watch/presentation/router/app_router.dart';

import 'app.dart';
import 'providers/providers.dart';

const String _hiveKeyStorageKey = 'token_watch_hive_aes_key';

Future<HiveAesCipher?> _loadOrCreateHiveCipher() async {
  try {
    const storage = FlutterSecureStorage(
      aOptions: AndroidOptions(),
      iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
    );
    var encodedKey = await storage.read(key: _hiveKeyStorageKey);
    if (encodedKey == null || encodedKey.isEmpty) {
      final newKey = Hive.generateSecureKey();
      encodedKey = base64UrlEncode(newKey);
      await storage.write(key: _hiveKeyStorageKey, value: encodedKey);
    }
    return HiveAesCipher(base64Url.decode(encodedKey));
  } catch (_) {
    return null;
  }
}

Future<Box> _openBoxSafely(String name, HiveAesCipher? cipher) async {
  if (cipher != null) {
    try {
      return await Hive.openBox(name, encryptionCipher: cipher);
    } catch (_) {
      // Fallback for legacy unencrypted boxes created in earlier builds
    }
  }
  try {
    return await Hive.openBox(name);
  } catch (_) {
    // Corrupted box or stale encryption key from a previous install: reset box cleanly
    await Hive.deleteBoxFromDisk(name);
    if (cipher != null) {
      return Hive.openBox(name, encryptionCipher: cipher);
    }
    return Hive.openBox(name);
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught platform error: $error');
    return true;
  };

  await Hive.initFlutter();
  final cipher = await _loadOrCreateHiveCipher();

  final boxes = await Future.wait([
    _openBoxSafely('provider_cache', cipher),
    _openBoxSafely('usage_history', cipher),
    _openBoxSafely('settings', cipher),
    _openBoxSafely('activity_events', cipher),
  ]);

  final hiveDatasource = HiveDatasource(
    providerBox: boxes[0],
    usageBox: boxes[1],
    settingsBox: boxes[2],
    activityBox: boxes[3],
  );
  await hiveDatasource.ensureSchemaMigrated();

  final container = ProviderContainer(
    overrides: [
      hiveDatasourceProvider.overrideWithValue(hiveDatasource),
    ],
  );

  final initialSettings = (await hiveDatasource.getSettings())?.toEntity();
  final initialRoute = (initialSettings?.hasCompletedOnboarding ?? false)
      ? '/overview'
      : '/onboarding';

  registerAllProviders();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: TokenWatchApp(
        router: AppRouter.createRouter(initialLocation: initialRoute),
      ),
    ),
  );
}
