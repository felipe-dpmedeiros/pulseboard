import 'package:intl/intl.dart';

class DateFormatter {
  const DateFormatter._();

  static String full(DateTime date) {
    return DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(date);
  }

  static String compact(DateTime date) {
    return DateFormat('dd/MM/yyyy', 'pt_BR').format(date);
  }

  static String withTime(DateTime date) {
    return DateFormat('dd/MM/yyyy HH:mm', 'pt_BR').format(date);
  }

  static String relativeLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final difference = target.difference(today).inDays;

    if (difference == 0) {
      return 'Hoje';
    }
    if (difference == 1) {
      return 'Amanha';
    }
    if (difference == -1) {
      return 'Ontem';
    }
    if (difference > 1 && difference < 7) {
      return DateFormat('EEEE', 'pt_BR').format(date);
    }
    return compact(date);
  }
}
