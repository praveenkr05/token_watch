import 'provider_id.dart';

enum ActivityEventType {
  refreshSuccess('Refresh succeeded'),
  thresholdWarning('Usage threshold warning'),
  limitReached('Usage limit reached'),
  authFailure('Authentication failed'),
  connectionFailure('Connection failed'),
  credentialUpdated('Credentials updated'),
  providerToggled('Provider status changed');

  final String label;
  const ActivityEventType(this.label);
}

class ActivityEvent {
  final String id;
  final ProviderId providerId;
  final ActivityEventType type;
  final String message;
  final DateTime timestamp;

  const ActivityEvent({
    required this.id,
    required this.providerId,
    required this.type,
    required this.message,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'providerId': providerId.id,
        'type': type.name,
        'message': message,
        'timestamp': timestamp.toIso8601String(),
      };

  factory ActivityEvent.fromJson(Map<String, dynamic> json) {
    return ActivityEvent(
      id: json['id'] as String? ?? '',
      providerId: ProviderId.values.firstWhere(
        (e) => e.id == json['providerId'],
        orElse: () => ProviderId.openai,
      ),
      type: ActivityEventType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => ActivityEventType.refreshSuccess,
      ),
      message: json['message'] as String? ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
    );
  }
}
