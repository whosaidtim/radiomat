import 'dart:io';
import 'dart:typed_data';

final HttpClient _logoHttpClient = HttpClient()
  ..connectionTimeout = const Duration(seconds: 6)
  ..badCertificateCallback = (_, _, _) => true;

/// Lädt Logo-Bytes robust auf nativen Plattformen (Linux, Windows, Android)
/// inklusive Toleranz für fehlerhafte SSL-Zertifikate und Redirects.
Future<Uint8List?> fetchImageBytesNative(String url) async {
  Future<Uint8List?> tryFetch(String targetUrl) async {
    try {
      final uri = Uri.tryParse(targetUrl);
      if (uri == null || !uri.hasScheme) return null;
      final request = await _logoHttpClient.getUrl(uri);
      request.headers.set('User-Agent', 'Radiomat/1.1.0 (Flutter)');
      request.followRedirects = true;
      request.maxRedirects = 5;
      final response = await request.close();
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final bytes = await response.fold<List<int>>(
          <int>[],
          (prev, chunk) => prev..addAll(chunk),
        );
        if (bytes.isNotEmpty) {
          return Uint8List.fromList(bytes);
        }
      }
    } catch (_) {}
    return null;
  }

  // Bei http:// zuerst HTTPS versuchen, bei Fehlschlag auf HTTP zurückfallen
  if (url.startsWith('http://')) {
    final httpsUrl = 'https://${url.substring(7)}';
    final httpsBytes = await tryFetch(httpsUrl);
    if (httpsBytes != null) return httpsBytes;
  }
  return tryFetch(url);
}
