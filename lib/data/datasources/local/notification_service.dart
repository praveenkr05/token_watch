import 'package:flutter/services.dart';
import 'package:token_watch/domain/services/alert_service.dart';

/// Platform bridge for Android/iOS notification permissions and local alerts.
class NotificationService {
  NotificationService._();

  static const MethodChannel _channel =
      MethodChannel('com.token_watch/notifications');

  static Future<bool> areNotificationsEnabled() async {
    try {
      final result =
          await _channel.invokeMethod<bool>('areNotificationsEnabled');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? false;
    } on MissingPluginException {
      // In unit/widget tests or unsupported platforms, allow toggle state.
      return true;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod<bool>('openSettings');
    } on MissingPluginException {
      // No-op on unsupported platforms/tests.
    } on PlatformException {
      // No-op.
    }
  }

  static Future<void> showAlert(UsageAlert alert) async {
    try {
      await _channel.invokeMethod<bool>('showNotification', {
        'id': alert.providerId.index * 10 + alert.type.index,
        'title': alert.title,
        'body': alert.message,
      });
    } on MissingPluginException {
      // No-op on unsupported platforms/tests.
    } on PlatformException {
      // No-op.
    }
  }
}
