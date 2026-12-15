/// Keeps both the current draft and a message recovered after a failed rewind.
String mergeRecoveredDraft(String existing, String recovered) {
  final recoveredText = recovered.trim();
  if (recoveredText.isEmpty) return existing;
  final existingText = existing.trim();
  if (existingText.isEmpty || existingText == recoveredText) return recoveredText;
  if (existingText.contains(recoveredText)) return existing;
  return '$existing\n\n$recoveredText';
}
