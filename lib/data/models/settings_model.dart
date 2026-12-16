import 'package:token_watch/domain/entities/settings_config.dart';

class SettingsModel {
  final Map<String, dynamic> json;

  const SettingsModel(this.json);

  SettingsConfig toEntity() => SettingsConfig.fromJson(json);

  factory SettingsModel.fromEntity(SettingsConfig config) =>
      SettingsModel(config.toJson());

  Map<String, dynamic> toJson() => json;

  factory SettingsModel.fromJson(Map<String, dynamic> json) =>
      SettingsModel(Map<String, dynamic>.from(json));
}
