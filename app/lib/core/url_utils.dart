import 'package:url_launcher/url_launcher.dart';

/// Opens only normal web links; cleartext is limited to the local preview/sign-in loopback.
Uri? externalHttpUri(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
  if (uri.scheme == 'https') return uri;
  if (uri.scheme == 'http' && (uri.host == 'localhost' || uri.host == '127.0.0.1')) return uri;
  return null;
}

Future<bool> openExternalUrl(String raw) async {
  final uri = externalHttpUri(raw);
  if (uri == null) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
