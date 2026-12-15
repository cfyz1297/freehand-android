import 'dart:convert';

import 'package:http/http.dart' as http;

class ReleaseInfo {
  const ReleaseInfo({required this.version, required this.url, required this.name});
  final String version;
  final String url;
  final String name;
}

class UpdateChecker {
  UpdateChecker({http.Client? client, this.repo = 'cfyz1297/freehand-android'}) : _http = client ?? http.Client();

  final http.Client _http;
  final String repo;

  Future<ReleaseInfo> latest() async {
    final response = await _http.get(
      Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
      headers: const {'Accept': 'application/vnd.github+json', 'User-Agent': 'freehand-android'},
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('Update check failed (HTTP ${response.statusCode})');
    }
    final map = jsonDecode(utf8.decode(response.bodyBytes));
    if (map is! Map) throw const FormatException('The release response was not an object');
    final tag = '${map['tag_name'] ?? ''}'.trim();
    final version = tag.startsWith('v') ? tag.substring(1) : tag;
    final rawUrl = '${map['html_url'] ?? ''}';
    final uri = Uri.tryParse(rawUrl);
    if (!RegExp(r'^\d+(\.\d+){1,3}(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$').hasMatch(version) ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'github.com' ||
        !uri.path.startsWith('/$repo/releases/')) {
      throw const FormatException('The release response had an unexpected version or link');
    }
    return ReleaseInfo(version: version, url: uri.toString(), name: '${map['name'] ?? tag}');
  }

  void close() => _http.close();
}

/// Compares dotted versions with SemVer prerelease ordering; build metadata is ignored.
bool isNewerVersion(String current, String latest) {
  (List<int>, List<String>) parse(String value) {
    final withoutBuild = value.split('+').first;
    final dash = withoutBuild.indexOf('-');
    final core = dash < 0 ? withoutBuild : withoutBuild.substring(0, dash);
    final pre = dash < 0 ? const <String>[] : withoutBuild.substring(dash + 1).split('.');
    final parts = core
        .split('.')
        .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    return (parts, pre);
  }

  final (a, aPre) = parse(current);
  final (b, bPre) = parse(latest);
  for (var i = 0; i < (a.length > b.length ? a.length : b.length); i++) {
    final left = i < a.length ? a[i] : 0;
    final right = i < b.length ? b[i] : 0;
    if (right != left) return right > left;
  }
  if (aPre.isEmpty != bPre.isEmpty) return aPre.isNotEmpty;
  for (var i = 0; i < (aPre.length > bPre.length ? aPre.length : bPre.length); i++) {
    if (i >= aPre.length) return true;
    if (i >= bPre.length) return false;
    final left = aPre[i];
    final right = bPre[i];
    final leftNumber = int.tryParse(left);
    final rightNumber = int.tryParse(right);
    if (leftNumber != null && rightNumber != null) {
      if (rightNumber != leftNumber) return rightNumber > leftNumber;
    } else if (left != right) {
      if (leftNumber != null) return true;
      if (rightNumber != null) return false;
      return right.compareTo(left) > 0;
    }
  }
  return false;
}
