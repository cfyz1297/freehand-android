import 'package:intl/intl.dart';

String relativeTime(DateTime? time, {DateTime? now}) {
  if (time == null) return '';
  final current = now ?? DateTime.now();
  final diff = current.difference(time);
  if (diff.inSeconds < 45) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return DateFormat.MMMd().format(time);
}

String dayLabel(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final a = DateTime(current.year, current.month, current.day);
  final b = DateTime(time.year, time.month, time.day);
  final days = a.difference(b).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return DateFormat.EEEE().format(time);
  if (time.year == current.year) return DateFormat.MMMd().format(time);
  return DateFormat.yMMMd().format(time);
}

String compactTokens(int? tokens) {
  if (tokens == null || tokens <= 0) return '0';
  if (tokens < 1000) return '$tokens';
  if (tokens < 1000000) {
    final k = tokens / 1000;
    return '${k.toStringAsFixed(k >= 10 ? 0 : 1)}k';
  }
  final m = tokens / 1000000;
  return '${m.toStringAsFixed(m >= 10 ? 0 : 1)}M';
}

String fileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

String titleCase(String value) =>
    value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);

String pathName(String? path) {
  if (path == null || path.isEmpty) return 'No project';
  final clean = path.replaceAll(RegExp(r'/+$'), '');
  final parts = clean.split('/');
  return parts.isEmpty ? clean : parts.last;
}

String durationShort(Duration d) {
  if (d.inSeconds < 60) return '${d.inSeconds}s';
  if (d.inMinutes < 60) return '${d.inMinutes}m ${d.inSeconds % 60}s';
  return '${d.inHours}h ${d.inMinutes % 60}m';
}
