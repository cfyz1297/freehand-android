bool _isLoopback(String host) {
  final lower = host.toLowerCase();
  return lower == 'localhost' || lower == '127.0.0.1';
}

/// Validates a manual FreeHand server address and strips path/query credentials.
Uri parseServerUrl(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
    throw const FormatException('Enter a full http:// or https:// server address');
  }
  if (uri.userInfo.isNotEmpty) {
    throw const FormatException('Put the token in the token field, not in the address');
  }
  if (uri.scheme == 'http' && !_isLoopback(uri.host)) {
    throw const FormatException('Use https:// for a remote server. http:// is allowed only for localhost');
  }
  return Uri(scheme: uri.scheme, host: uri.host, port: uri.hasPort ? uri.port : null);
}

/// Keeps a provider base path, but refuses cleartext to remote hosts and URL credentials.
Uri? safeHttpBase(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
  if (uri.scheme == 'https') return uri;
  if (uri.scheme == 'http' && _isLoopback(uri.host)) return uri;
  return null;
}
