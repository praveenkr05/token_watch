import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef ProviderIdKey = String;

class SecureStorageDatasource {
  final FlutterSecureStorage storage;
  static const String _prefix = 'token_watch_';
  static const String _apiKeySuffix = '_api_key';

  const SecureStorageDatasource({required this.storage});

  String _keyFor(ProviderIdKey providerId, {String field = 'api_key'}) {
    if (field == 'api_key') {
      return '$_prefix$providerId$_apiKeySuffix';
    }
    return '$_prefix${providerId}_field_$field';
  }

  Future<String?> getApiKey(ProviderIdKey providerId) async {
    try {
      return await storage.read(key: _keyFor(providerId));
    } catch (_) {
      return null;
    }
  }

  Future<void> setApiKey(ProviderIdKey providerId, String key) async {
    await storage.write(key: _keyFor(providerId), value: key);
  }

  Future<void> deleteApiKey(ProviderIdKey providerId) async {
    try {
      await storage.delete(key: _keyFor(providerId));
    } catch (_) {}
  }

  Future<String?> getCredential(
    ProviderIdKey providerId, {
    String field = 'api_key',
  }) async {
    try {
      return await storage.read(key: _keyFor(providerId, field: field));
    } catch (_) {
      return null;
    }
  }

  Future<void> setCredential(
    ProviderIdKey providerId,
    String value, {
    String field = 'api_key',
  }) async {
    await storage.write(
      key: _keyFor(providerId, field: field),
      value: value,
    );
  }

  Future<void> deleteCredential(
    ProviderIdKey providerId, {
    String field = 'api_key',
  }) async {
    try {
      await storage.delete(key: _keyFor(providerId, field: field));
    } catch (_) {}
  }

  static const List<String> _knownFields = [
    'api_key',
    'org',
    'org_id',
    'team_id',
    'region',
    'workspace_id',
  ];

  Future<Map<String, String>> getCredentialsForProvider(
    ProviderIdKey providerId,
  ) async {
    final result = <String, String>{};
    try {
      final all = await storage.readAll();
      final apiKeyKey = _keyFor(providerId);
      if (all.containsKey(apiKeyKey) && (all[apiKeyKey]?.isNotEmpty ?? false)) {
        result['api_key'] = all[apiKeyKey]!;
      }
      final fieldPrefix = '$_prefix${providerId}_field_';
      for (final entry in all.entries) {
        if (entry.key.startsWith(fieldPrefix) && entry.value.isNotEmpty) {
          final fieldName = entry.key.substring(fieldPrefix.length);
          result[fieldName] = entry.value;
        }
      }
      if (result.isNotEmpty) return result;
    } catch (_) {
      // Fall back to direct per-key reads if readAll() fails on Android Keystore.
    }

    for (final field in _knownFields) {
      final val = await getCredential(providerId, field: field);
      if (val != null && val.isNotEmpty) {
        result[field] = val;
      }
    }
    return result;
  }

  Future<void> deleteProviderCredentials(ProviderIdKey providerId) async {
    final all = await storage.readAll();
    final fieldPrefix = '$_prefix${providerId}_field_';
    final apiKeyKey = _keyFor(providerId);
    for (final key in all.keys) {
      if (key == apiKeyKey || key.startsWith(fieldPrefix)) {
        await storage.delete(key: key);
      }
    }
  }

  Future<Map<ProviderIdKey, String>> getAllApiKeys() async {
    final all = await storage.readAll();
    final Map<ProviderIdKey, String> result = {};
    for (final entry in all.entries) {
      if (entry.key.startsWith(_prefix)) {
        final key = entry.key.substring(_prefix.length);
        if (key.endsWith(_apiKeySuffix)) {
          final providerId = key.substring(
            0,
            key.length - _apiKeySuffix.length,
          );
          result[providerId] = entry.value;
        }
      }
    }
    return result;
  }

  Future<void> clearAll() async {
    final all = await storage.readAll();
    final keysToDelete = <String>[];
    for (final entry in all.entries) {
      if (entry.key.startsWith(_prefix)) keysToDelete.add(entry.key);
    }
    for (final key in keysToDelete) {
      await storage.delete(key: key);
    }
  }

  /// Returns a safe masked representation of a secret for UI display.
  static String maskSecret(String secret) {
    final trimmed = secret.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.length <= 2) {
      return '•' * trimmed.length;
    }
    if (trimmed.length <= 8) {
      return '${'•' * (trimmed.length - 2)}${trimmed.substring(trimmed.length - 2)}';
    }
    final prefix = trimmed.substring(0, 4);
    final suffix = trimmed.substring(trimmed.length - 4);
    return '$prefix••••••••$suffix';
  }
}
