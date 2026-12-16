import 'dart:async';

import 'package:token_watch/data/datasources/local/hive_datasource.dart';
import 'package:token_watch/data/datasources/local/secure_storage_datasource.dart';
import 'package:token_watch/data/models/settings_model.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/settings_config.dart';
import 'package:token_watch/domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final HiveDatasource hiveDatasource;
  final SecureStorageDatasource secureStorageDatasource;
  final StreamController<SettingsConfig> _controller =
      StreamController<SettingsConfig>.broadcast();

  SettingsRepositoryImpl({
    required this.hiveDatasource,
    required this.secureStorageDatasource,
  });

  @override
  Future<SettingsConfig> getSettings() async {
    final model = await hiveDatasource.getSettings();
    if (model == null) return SettingsConfig.defaultConfig();
    return model.toEntity();
  }

  @override
  Future<void> saveSettings(SettingsConfig config) async {
    final model = SettingsModel.fromEntity(config);
    await hiveDatasource.saveSettings(model);
    if (!_controller.isClosed) {
      _controller.add(config);
    }
  }

  @override
  Stream<SettingsConfig> watchSettings() => _controller.stream;

  @override
  Future<String?> getCredential(
    ProviderId id, {
    String field = 'api_key',
  }) async {
    return secureStorageDatasource.getCredential(id.id, field: field);
  }

  @override
  Future<Map<String, String>> getAllCredentialsForProvider(
    ProviderId id,
  ) async {
    return secureStorageDatasource.getCredentialsForProvider(id.id);
  }

  @override
  Future<Map<ProviderId, Map<String, String>>> getAllCredentials() async {
    final result = <ProviderId, Map<String, String>>{};
    for (final id in ProviderId.values) {
      final creds = await secureStorageDatasource.getCredentialsForProvider(
        id.id,
      );
      if (creds.isNotEmpty) {
        result[id] = creds;
      }
    }
    return result;
  }

  @override
  Future<void> setCredential(
    ProviderId id,
    String value, {
    String field = 'api_key',
  }) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      await secureStorageDatasource.deleteCredential(id.id, field: field);
    } else {
      await secureStorageDatasource.setCredential(
        id.id,
        trimmed,
        field: field,
      );
    }
  }

  @override
  Future<void> deleteCredentials(ProviderId id) async {
    await secureStorageDatasource.deleteProviderCredentials(id.id);
  }

  @override
  Future<bool> hasCredentials(ProviderId id) async {
    final creds = await secureStorageDatasource.getCredentialsForProvider(
      id.id,
    );
    return creds.isNotEmpty;
  }

  void dispose() {
    _controller.close();
  }
}
