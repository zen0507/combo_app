import 'package:intl/intl.dart';

/// Shared formatting utilities for dates, currency amounts, and file sizes.
class AppFormatters {
  AppFormatters._();

  static String currency(double amount, {String symbol = r'$'}) {
    final absVal = amount.abs();
    final formatted = NumberFormat('#,##0.00').format(absVal);
    final sign = amount < 0 ? '-' : '';
    return '$sign$symbol$formatted';
  }

  static String compactCurrency(double amount, {String symbol = r'$'}) {
    final absVal = amount.abs();
    final formatted = NumberFormat.compact().format(absVal);
    final sign = amount < 0 ? '-' : '';
    return '$sign$symbol$formatted';
  }

  static String shortDate(DateTime date) {
    return DateFormat('MMM d, yyyy').format(date);
  }

  static String shortDateTime(DateTime date) {
    return DateFormat('MMM d, yyyy • HH:mm').format(date);
  }

  static String relativeDay(DateTime date, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = target.difference(today).inDays;

    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    if (diff > 1 && diff <= 6) return 'In $diff days';
    if (diff < -1 && diff >= -6) return '${diff.abs()} days ago';
    return shortDate(date);
  }

  static String fileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}
