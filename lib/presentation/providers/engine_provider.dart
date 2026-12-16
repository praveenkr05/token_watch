import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:token_watch/data/datasources/local/hive_datasource.dart';
import 'package:token_watch/data/datasources/local/secure_storage_datasource.dart';
import 'package:token_watch/data/repositories/provider_repository_impl.dart';
import 'package:token_watch/data/repositories/settings_repository_impl.dart';
import 'package:token_watch/domain/engine/fetch_orchestrator.dart';
import 'package:token_watch/domain/engine/provider_engine.dart';
import 'package:token_watch/domain/engine/provider_registry.dart';
import 'package:token_watch/domain/repositories/provider_repository.dart';
import 'package:token_watch/domain/repositories/settings_repository.dart';

final hiveDatasourceProvider = Provider<HiveDatasource>((ref) {
  throw UnimplementedError('HiveDatasource must be overridden in main.dart');
});

final _secureStorage = const FlutterSecureStorage(
  aOptions: AndroidOptions(encryptedSharedPreferences: true),
  iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
);

final secureStorageProvider = Provider<SecureStorageDatasource>((ref) {
  return SecureStorageDatasource(storage: _secureStorage);
});

final providerRegistryProvider = Provider<ProviderRegistry>((ref) {
  return ProviderRegistry();
});

final providerRepositoryProvider = Provider<ProviderRepository>((ref) {
  final hiveDs = ref.watch(hiveDatasourceProvider);
  return ProviderRepositoryImpl(hiveDatasource: hiveDs);
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final hiveDs = ref.watch(hiveDatasourceProvider);
  final secureDs = ref.watch(secureStorageProvider);
  final repo = SettingsRepositoryImpl(
    hiveDatasource: hiveDs,
    secureStorageDatasource: secureDs,
  );
  ref.onDispose(repo.dispose);
  return repo;
});

final providerEngineProvider = Provider<ProviderEngine>((ref) {
  final registry = ref.watch(providerRegistryProvider);
  final repo = ref.watch(providerRepositoryProvider);
  final engine = ProviderEngine(
    registry: registry,
    orchestrator: FetchOrchestrator(registry: registry),
    repository: repo,
  );
  ref.onDispose(engine.dispose);
  return engine;
});

// Alias for backwards compatibility
final providerEngineProviderAlias = Provider<ProviderEngine>((ref) {
  return ref.watch(providerEngineProvider);
});
