import 'package:intl/intl.dart';

/// Formats a Unix epoch timestamp into a concise Lichess-style relative label.
String formatRelativeTime(int epochMs) {
  if (epochMs <= 0) return '';
  final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
  final now = DateTime.now();
  final diff = now.difference(dt);

  if (diff.isNegative || diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays == 1) return 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return DateFormat('MMM d').format(dt);
}

/// Formats total played duration concisely (e.g. `1h 24m`, `12m`, `<1m`).
String formatPlayDuration(int ms) {
  if (ms <= 0) return '0m';
  final totalMinutes = (ms / 60000).floor();
  if (totalMinutes < 1) return '<1m';
  final hours = totalMinutes ~/ 60;
  final mins = totalMinutes % 60;
  if (hours == 0) return '${mins}m';
  return '${hours}h ${mins}m';
}
