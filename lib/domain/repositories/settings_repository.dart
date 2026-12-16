import '../entities/provider_id.dart';
import '../entities/settings_config.dart';

/// Domain contract for application settings and secure credential management.
abstract class SettingsRepository {
  Future<SettingsConfig> getSettings();
  Future<void> saveSettings(SettingsConfig config);
  Stream<SettingsConfig> watchSettings();

  Future<String?> getCredential(ProviderId id, {String field = 'api_key'});
  Future<Map<String, String>> getAllCredentialsForProvider(ProviderId id);
  Future<Map<ProviderId, Map<String, String>>> getAllCredentials();
  Future<void> setCredential(
    ProviderId id,
    String value, {
    String field = 'api_key',
  });
  Future<void> deleteCredentials(ProviderId id);
  Future<bool> hasCredentials(ProviderId id);
}
