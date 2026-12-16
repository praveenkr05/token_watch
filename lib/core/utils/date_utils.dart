import 'package:intl/intl.dart';

class TokenDateUtils {
  static String format(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String formatShortDate(DateTime date) {
    return DateFormat('MMM d').format(date);
  }

  static String formatDateTime(DateTime date) {
    return DateFormat('MMM d, HH:mm').format(date.toLocal());
  }

  static String formatRelative(DateTime? date) {
    if (date == null) return 'Never';
    final diff = DateTime.now().difference(date);
    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d').format(date.toLocal());
  }

  static String formatResetCountdown(DateTime? resetAt) {
    if (resetAt == null) return 'Not available';
    final diff = resetAt.difference(DateTime.now());
    if (diff.isNegative) return 'Resetting soon';
    if (diff.inDays >= 1) return 'Resets in ${diff.inDays}d';
    if (diff.inHours >= 1) return 'Resets in ${diff.inHours}h';
    return 'Resets in ${diff.inMinutes}m';
  }

  static String formatCompactTokens(int? count) {
    if (count == null) return 'N/A';
    if (count >= 1000000000) {
      return '${(count / 1000000000).toStringAsFixed(2)}B';
    }
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(2)}M';
    }
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return count.toString();
  }

  static String currencySymbol(String currency) {
    return switch (currency.toUpperCase()) {
      'USD' => '\$',
      'EUR' => '€',
      'GBP' => '£',
      'INR' => '₹',
      'CNY' || 'JPY' => '¥',
      _ => '$currency ',
    };
  }

  static String formatCost(double? cost, {String currency = 'USD'}) {
    if (cost == null) return 'N/A';
    final symbol = currencySymbol(currency);
    if (cost == 0) return '${symbol}0.00';
    if (cost < 0.01) return '$symbol${cost.toStringAsFixed(4)}';
    return '$symbol${cost.toStringAsFixed(2)}';
  }
}
