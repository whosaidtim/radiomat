import 'dart:io';
import 'dart:typed_data';

final HttpClient _logoHttpClient = HttpClient()
  ..connectionTimeout = const Duration(seconds: 6)
  ..badCertificateCallback = (_, _, _) => true;

/// Lädt Logo-Bytes robust auf nativen Plattformen (Linux, Windows, Android)
/// inklusive HTTPS/HTTP-Wechsellogik, Redirects, SSL-Toleranz und optionalem
/// Domain-Favicon-Fallback über [homepageUrl].
Future<Uint8List?> fetchImageBytesNative(
  String faviconUrl, {
  String homepageUrl = '',
}) async {
  Future<Uint8List?> tryFetch(String targetUrl) async {
    try {
      final uri = Uri.tryParse(targetUrl);
      if (uri == null || !uri.hasScheme) return null;
      final request = await _logoHttpClient.getUrl(uri);
      request.headers.set('User-Agent',
          'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Radiomat/1.2');
      request.headers.set(
          'Accept', 'image/avif,image/webp,image/apng,image/png,image/jpeg,image/*,*/*;q=0.8');
      request.followRedirects = true;
      request.maxRedirects = 5;
      final response = await request.close();
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final contentType =
            response.headers.value(HttpHeaders.contentTypeHeader) ?? '';
        if (contentType.contains('text/html')) return null;
        final bytes = await response.fold<List<int>>(
          <int>[],
          (prev, chunk) => prev..addAll(chunk),
        );
        if (bytes.length > 32) {
          return Uint8List.fromList(bytes);
        }
      }
    } catch (_) {}
    return null;
  }

  final candidates = <String>[];
  final trimmedFav = faviconUrl.trim();
  if (trimmedFav.isNotEmpty) {
    if (trimmedFav.startsWith('http://')) {
      candidates.add('https://${trimmedFav.substring(7)}');
      candidates.add(trimmedFav);
    } else if (trimmedFav.startsWith('https://')) {
      candidates.add(trimmedFav);
      candidates.add('http://${trimmedFav.substring(8)}');
    } else {
      candidates.add(trimmedFav);
    }
  }

  final trimmedHome = homepageUrl.trim();
  if (trimmedHome.isNotEmpty) {
    final homeUri = Uri.tryParse(trimmedHome);
    if (homeUri != null && homeUri.host.isNotEmpty) {
      final scheme = homeUri.scheme.isNotEmpty ? homeUri.scheme : 'https';
      candidates.add('$scheme://${homeUri.host}/apple-touch-icon.png');
      candidates.add('$scheme://${homeUri.host}/favicon.ico');
    }
  }

  for (final url in candidates) {
    final bytes = await tryFetch(url);
    if (bytes != null) return bytes;
  }
  return null;
}
