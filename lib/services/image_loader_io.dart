import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Mindestbreite/-höhe für akzeptierte Senderlogos.
const int logoMinDimension = 160;

const Duration _cacheTtl = Duration(days: 30);
const int _maxImageBytes = 6 * 1024 * 1024;
const int _maxHtmlBytes = 2 * 1024 * 1024;

final HttpClient _httpClient = HttpClient()
  ..connectionTimeout = const Duration(seconds: 6)
  ..badCertificateCallback = (_, _, _) => true;

final Map<String, Uint8List?> _memoryCache = {};
final Map<String, _PendingLogo> _pending = {};
int _activeIcyChecks = 0;
int _activeFetches = 0;
final List<Completer<void>> _fetchWaiters = [];

class _ProgressHub {
  final List<void Function(Uint8List bytes, int dimension)> _listeners = [];
  Uint8List? lastBytes;
  int lastDimension = 0;

  void add(void Function(Uint8List bytes, int dimension)? listener) {
    if (listener == null) return;
    if (lastBytes != null) {
      listener(lastBytes!, lastDimension);
    }
    _listeners.add(listener);
  }

  void emit(Uint8List bytes, int dimension) {
    lastBytes = bytes;
    lastDimension = dimension;
    for (final listener in List.of(_listeners)) {
      listener(bytes, dimension);
    }
  }
}

class _PendingLogo {
  final Future<Uint8List?> future;
  final _ProgressHub hub;

  const _PendingLogo(this.future, this.hub);
}

Future<T> _withFetchSlot<T>(Future<T> Function() action) async {
  while (_activeFetches >= 8) {
    final waiter = Completer<void>();
    _fetchWaiters.add(waiter);
    await waiter.future;
  }
  _activeFetches++;
  try {
    return await action();
  } finally {
    _activeFetches--;
    if (_fetchWaiters.isNotEmpty) {
      _fetchWaiters.removeAt(0).complete();
    }
  }
}

/// Löst ein Senderlogo über mehrere kostenlose Quellen auf und cached das
/// Ergebnis auf der Platte. Reihenfolge:
/// 1. In-Memory-/Platten-Cache
/// 2. favicon von radio-browser
/// 3. Logo-Metadaten der Sender-Website (og:image, apple-touch-icon, Manifest)
/// 4. übliche Icon-Pfade der Domain
/// 5. icy-logo / icy-url aus dem Stream-Header (letzter Fallback)
Future<Uint8List?> resolveStationLogo({
  required String cacheKey,
  String faviconUrl = '',
  String homepageUrl = '',
  String streamUrl = '',
  void Function(Uint8List bytes, int dimension)? onProgress,
}) {
  final key = 'v2|$cacheKey|${faviconUrl.trim()}|'
      '${homepageUrl.trim()}|${streamUrl.trim()}';
  if (_memoryCache.containsKey(key)) {
    return Future.value(_memoryCache[key]);
  }
  final pending = _pending[key];
  if (pending != null) {
    pending.hub.add(onProgress);
    return pending.future;
  }

  final hub = _ProgressHub();
  hub.add(onProgress);
  final future = _resolveLogo(
    key: key,
    faviconUrl: faviconUrl,
    homepageUrl: homepageUrl,
    streamUrl: streamUrl,
    onProgress: hub.emit,
  ).whenComplete(() => _pending.remove(key));
  _pending[key] = _PendingLogo(future, hub);
  return future;
}

Future<Uint8List?> _resolveLogo({
  required String key,
  required String faviconUrl,
  required String homepageUrl,
  required String streamUrl,
  void Function(Uint8List bytes, int dimension)? onProgress,
}) async {
  final hash = _hashKey(key);
  final cached = await _readCachedImage(hash);
  final now = DateTime.now();

  if (cached != null && now.difference(cached.modified) <= _cacheTtl) {
    _memoryCache[key] = cached.bytes;
    return cached.bytes;
  }

  final result = await _withFetchSlot(
    () => _fetchBestLogo(
      faviconUrl: faviconUrl,
      homepageUrl: homepageUrl,
      streamUrl: streamUrl,
      onProgress: onProgress,
    ),
  );

  if (result.bytes != null) {
    _memoryCache[key] = result.bytes;
    await _writeCachedImage(hash, result.bytes!);
    return result.bytes;
  }

  if (cached != null) {
    // Veralteten Cache lieber anzeigen als gar nichts.
    _memoryCache[key] = cached.bytes;
    return cached.bytes;
  }

  _memoryCache[key] = null;
  return null;
}

/// Ein einzelnes Suchergebnis für die Logo-Auswahl.
class LogoSearchResult {
  final Uint8List bytes;
  final String source;
  final int width;
  final int height;

  const LogoSearchResult({
    required this.bytes,
    required this.source,
    required this.width,
    required this.height,
  });

  int get dimension => math.max(width, height);
}

/// Sucht mehrere Logo-Kandidaten aus kostenlosen Online-Quellen:
/// radio-browser-Favicon, Sender-Website (inkl. Manifest und Logo-Bildern),
/// übliche Icon-/Logo-Pfade, ICY-Header und Wikimedia Commons.
Future<List<LogoSearchResult>> searchStationLogos({
  required String stationName,
  String searchQuery = '',
  String faviconUrl = '',
  String homepageUrl = '',
  String streamUrl = '',
  void Function(LogoSearchResult result)? onResult,
}) async {
  final candidates = await _collectLogoSearchCandidates(
    stationName: stationName,
    searchQuery: searchQuery,
    faviconUrl: faviconUrl,
    homepageUrl: homepageUrl,
    streamUrl: streamUrl,
  );

  final results = <LogoSearchResult>[];
  final seenImages = <String>{};
  final seenUrls = <String>{};

  for (var i = 0; i < candidates.length; i += 8) {
    final chunk = candidates.skip(i).take(8);
    await Future.wait(chunk.map((candidate) async {
      for (final url in _urlVariants(candidate.url)) {
        if (!seenUrls.add(url)) continue;
        final bytes = await _fetchImage(
          url,
          timeout: const Duration(seconds: 5),
        );
        if (bytes == null) continue;
        final size = await _decodeImageSize(bytes);
        if (size == null) continue;
        if (size.width < 64 || size.height < 64) continue;
        final fingerprint =
            '${bytes.length}:${size.width}x${size.height}:${bytes[0]}:'
            '${bytes[bytes.length ~/ 2]}:${bytes[bytes.length - 1]}';
        if (!seenImages.add(fingerprint)) continue;
        final result = LogoSearchResult(
          bytes: bytes,
          source: candidate.source,
          width: size.width,
          height: size.height,
        );
        results.add(result);
        onResult?.call(result);
        break;
      }
    }));
  }

  results.sort((a, b) => b.dimension.compareTo(a.dimension));
  return results;
}

Future<List<({String url, String source})>> _collectLogoSearchCandidates({
  required String stationName,
  required String searchQuery,
  required String faviconUrl,
  required String homepageUrl,
  required String streamUrl,
}) async {
  final candidates = <({String url, String source})>[];
  final seen = <String>{};

  void add(String url, String source) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    if (seen.add(trimmed)) {
      candidates.add((url: trimmed, source: source));
    }
  }

  if (faviconUrl.trim().isNotEmpty) {
    add(faviconUrl, 'radio-browser');
  }

  final stream = streamUrl.trim();
  final wikiQuery = searchQuery.trim().isEmpty
      ? stationName
      : searchQuery.trim();
  final wikiFuture = _wikimediaLogoUrls(wikiQuery);
  final Future<_IcyCandidates?> icyFuture = stream.isEmpty
      ? Future<_IcyCandidates?>.value(null)
      : _icyCandidates(stream);

  final home = homepageUrl.trim();
  Uri? homeUri = Uri.tryParse(home);
  if (homeUri != null && !homeUri.hasScheme) homeUri = null;
  if (homeUri == null && stream.isNotEmpty) {
    final streamUri = Uri.tryParse(stream);
    if (streamUri != null && streamUri.host.isNotEmpty) {
      homeUri = Uri.parse('${streamUri.scheme}://${streamUri.host}');
    }
  }
  if (homeUri != null) {
    final html = await _fetchText(homeUri);
    if (html != null && html.isNotEmpty) {
      final metadata = _parseWebsiteMetadata(html, homeUri);
      for (final url in metadata.urls) {
        add(url, 'Sender-Website');
      }
      if (metadata.manifestUrl != null) {
        for (final url in await _manifestIcons(metadata.manifestUrl!)) {
          add(url, 'Web-Manifest');
        }
      }
      for (final tag
          in RegExp(r'<img\b[^>]*>', caseSensitive: false).allMatches(html)) {
        final attrs = _parseAttributes(tag.group(0)!);
        final src = attrs['src']?.trim();
        if (src == null || src.isEmpty) continue;
        final alt = (attrs['alt'] ?? '').toLowerCase();
        final lowerSrc = src.toLowerCase();
        if (alt.contains('logo') ||
            lowerSrc.contains('logo') ||
            lowerSrc.contains('brand')) {
          add(_resolveUrl(homeUri, src), 'Sender-Website');
        }
      }
    }
    for (final url in _commonIconUrls(homeUri)) {
      add(url, 'Website-Icon');
    }
    for (final url in _logoGuessUrls(homeUri)) {
      add(url, 'Website-Logo');
    }
  }

  final icy = await icyFuture;
  if (icy != null) {
    for (final url in icy.urls) {
      add(url, 'Stream-Header');
    }
    if (icy.homepage != null) {
      final html = await _fetchText(icy.homepage!);
      if (html != null && html.isNotEmpty) {
        final metadata = _parseWebsiteMetadata(html, icy.homepage!);
        for (final url in metadata.urls) {
          add(url, 'ICY-Website');
        }
      }
    }
  }

  for (final url in await wikiFuture) {
    add(url, 'Wikimedia Commons');
  }

  return candidates;
}

List<String> _logoGuessUrls(Uri home) {
  final origin = '${home.scheme}://${home.host}'
      '${home.hasPort ? ':${home.port}' : ''}';
  return [
    '$origin/logo.png',
    '$origin/images/logo.png',
    '$origin/img/logo.png',
    '$origin/assets/logo.png',
    '$origin/static/logo.png',
    '$origin/logos/logo.png',
  ];
}

Future<List<String>> _wikimediaLogoUrls(String stationName) async {
  final name = stationName.trim();
  if (name.isEmpty) return const [];
  try {
    final uri = Uri.https('commons.wikimedia.org', '/w/api.php', {
      'action': 'query',
      'generator': 'search',
      'gsrsearch': '$name logo',
      'gsrnamespace': '6',
      'gsrlimit': '8',
      'prop': 'imageinfo',
      'iiprop': 'url|size|mime',
      'iiurlwidth': '800',
      'format': 'json',
    });
    final raw = await _fetchText(
      uri,
      timeout: const Duration(seconds: 5),
    );
    if (raw == null || raw.isEmpty) return const [];
    final decoded = json.decode(raw);
    if (decoded is! Map<String, dynamic>) return const [];
    final query = decoded['query'];
    if (query is! Map<String, dynamic>) return const [];
    final pages = query['pages'];
    if (pages is! Map<String, dynamic>) return const [];

    final urls = <String>[];
    for (final page in pages.values) {
      if (page is! Map<String, dynamic>) continue;
      final imageInfo = page['imageinfo'];
      if (imageInfo is! List<dynamic> || imageInfo.isEmpty) continue;
      final info = imageInfo.first;
      if (info is! Map<String, dynamic>) continue;
      final mime = (info['mime'] as String? ?? '').toLowerCase();
      if (!mime.startsWith('image/')) continue;
      final url = (info['thumburl'] as String? ??
              info['url'] as String? ??
              '')
          .trim();
      if (url.isNotEmpty) urls.add(url);
    }
    return urls;
  } catch (_) {
    return const [];
  }
}


Future<_LogoFetchResult> _fetchBestLogo({
  required String faviconUrl,
  required String homepageUrl,
  required String streamUrl,
  void Function(Uint8List bytes, int dimension)? onProgress,
}) async {
  final accumulator = _LogoAccumulator(onProgress);
  final seen = <String>{};

  Future<void> tryUrls(Iterable<String> urls) async {
    final pending = <String>[];
    for (final raw in urls) {
      for (final url in _urlVariants(raw)) {
        if (seen.add(url)) pending.add(url);
      }
    }

    // Kleine Wellen, damit das erste brauchbare Logo schnell erscheint.
    for (var i = 0; i < pending.length; i += 4) {
      final chunk = pending.skip(i).take(4);
      await Future.wait(chunk.map((url) async {
        final bytes = await _fetchImage(url);
        if (bytes == null) return;
        final dimension = await _imageDimension(bytes);
        accumulator.offer(bytes, dimension);
      }));
      // Ab 512px ist die Qualität für die Kacheln mehr als ausreichend.
      if (accumulator.dimension >= 512) return;
    }
  }

  final favicon = faviconUrl.trim();
  final home = homepageUrl.trim();
  Uri? homeUri = Uri.tryParse(home);
  if (homeUri != null && !homeUri.hasScheme) homeUri = null;

  // Favicon und Website-Metadaten parallel starten, damit das erste Logo
  // nicht auf die komplette Website-Analyse warten muss.
  final faviconTask =
      favicon.isEmpty ? Future<void>.value() : tryUrls([favicon]);
  final commonTask = favicon.isEmpty && homeUri != null
      ? tryUrls(_commonIconUrls(homeUri))
      : Future<void>.value();
  final websiteTask = () async {
    final uri = homeUri;
    if (uri == null) return;
    final html = await _fetchText(uri);
    if (html == null || html.isEmpty) return;
    final metadata = _parseWebsiteMetadata(html, uri);
    final manifestTask = metadata.manifestUrl == null
        ? Future<List<String>>.value(const [])
        : _manifestIcons(metadata.manifestUrl!);
    await tryUrls(metadata.urls);
    await tryUrls(await manifestTask);
    if (accumulator.dimension == 0) {
      await tryUrls(_commonIconUrls(uri));
    }
  }();

  await Future.wait([faviconTask, commonTask, websiteTask]);

  // Letzter Fallback: Der Stream selbst kann ein Logo im ICY-Header führen.
  final stream = streamUrl.trim();
  if (stream.isNotEmpty && accumulator.dimension == 0) {
    final icy = await _icyCandidates(stream);
    if (!icy.attempted) {
      return _LogoFetchResult(
        bytes: accumulator.bytes,
        dimension: accumulator.dimension,
      );
    }
    if (icy.urls.isNotEmpty) {
      await tryUrls(icy.urls);
    }
    if (accumulator.dimension == 0 && icy.homepage != null) {
      final html = await _fetchText(icy.homepage!);
      if (html != null && html.isNotEmpty) {
        final metadata = _parseWebsiteMetadata(html, icy.homepage!);
        await tryUrls(metadata.urls);
        if (metadata.manifestUrl != null) {
          await tryUrls(await _manifestIcons(metadata.manifestUrl!));
        }
      }
    }
  }

  return _LogoFetchResult(
    bytes: accumulator.bytes,
    dimension: accumulator.dimension,
  );
}

class _LogoAccumulator {
  final void Function(Uint8List bytes, int dimension)? onProgress;
  Uint8List? bytes;
  int dimension = 0;

  _LogoAccumulator(this.onProgress);

  void offer(Uint8List candidate, int candidateDimension) {
    if (candidateDimension < logoMinDimension) return;
    if (candidateDimension <= dimension) return;
    bytes = candidate;
    dimension = candidateDimension;
    onProgress?.call(candidate, candidateDimension);
  }
}

/// Extrahiert Logo-URLs und die Manifest-URL aus dem HTML der Sender-Website.
({List<String> urls, String? manifestUrl}) _parseWebsiteMetadata(
  String html,
  Uri home,
) {
  final urls = <String>[];
  final linkTags = RegExp(r'<link\b[^>]*>', caseSensitive: false)
      .allMatches(html)
      .map((m) => m.group(0)!);
  final metaTags = RegExp(r'<meta\b[^>]*>', caseSensitive: false)
      .allMatches(html)
      .map((m) => m.group(0)!);

  for (final tag in metaTags) {
    final attrs = _parseAttributes(tag);
    final property =
        (attrs['property'] ?? attrs['name'] ?? '').trim().toLowerCase();
    if (property == 'og:image' ||
        property == 'og:image:url' ||
        property == 'og:image:secure_url' ||
        property == 'twitter:image' ||
        property == 'twitter:image:src') {
      final content = attrs['content']?.trim();
      if (content != null && content.isNotEmpty) {
        urls.add(_resolveUrl(home, content));
      }
    }
  }

  String? manifestUrl;
  final iconUrls = <String>[];
  for (final tag in linkTags) {
    final attrs = _parseAttributes(tag);
    final rel = (attrs['rel'] ?? '').trim().toLowerCase();
    final href = attrs['href']?.trim();
    if (href == null || href.isEmpty) continue;

    if (rel.contains('manifest')) {
      manifestUrl ??= _resolveUrl(home, href);
    } else if (rel.contains('apple-touch-icon')) {
      iconUrls.add(_resolveUrl(home, href));
    } else if (rel.split(RegExp(r'\s+')).any((r) => r == 'icon')) {
      iconUrls.add(_resolveUrl(home, href));
    } else if (rel == 'image_src') {
      urls.add(_resolveUrl(home, href));
    }
  }

  urls.addAll(iconUrls);
  return (urls: urls, manifestUrl: manifestUrl);
}

/// Liest die größten Icons aus einem Web-App-Manifest.
Future<List<String>> _manifestIcons(String manifestUrl) async {
  final manifestUri = Uri.tryParse(manifestUrl);
  if (manifestUri == null || !manifestUri.hasScheme) return const [];
  final raw = await _fetchText(manifestUri);
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = json.decode(raw);
    if (decoded is! Map<String, dynamic>) return const [];
    final icons = decoded['icons'];
    if (icons is! List<dynamic>) return const [];

    final entries = <({String src, int size})>[];
    for (final icon in icons) {
      if (icon is! Map<String, dynamic>) continue;
      final src = (icon['src'] as String? ?? '').trim();
      if (src.isEmpty) continue;
      final type = (icon['type'] as String? ?? '').toLowerCase();
      if (type.contains('svg')) continue;
      final sizes = (icon['sizes'] as String? ?? '').toLowerCase();
      final match = RegExp(r'(\d+)x(\d+)').firstMatch(sizes);
      final size = match == null
          ? 0
          : math.max(
              int.tryParse(match.group(1)!) ?? 0,
              int.tryParse(match.group(2)!) ?? 0,
            );
      entries.add((src: _resolveUrl(Uri.parse(manifestUrl), src), size: size));
    }

    entries.sort((a, b) => b.size.compareTo(a.size));
    return entries.map((e) => e.src).toList();
  } catch (_) {
    return const [];
  }
}

List<String> _commonIconUrls(Uri home) {
  final origin = '${home.scheme}://${home.host}'
      '${home.hasPort ? ':${home.port}' : ''}';
  return [
    '$origin/apple-touch-icon.png',
    '$origin/apple-touch-icon-precomposed.png',
    '$origin/favicon.png',
    '$origin/favicon.ico',
  ];
}

/// Versucht zusätzlich das jeweils andere HTTP-Schema.
List<String> _urlVariants(String raw) {
  final url = raw.trim();
  if (url.isEmpty) return const [];
  if (url.startsWith('//')) return ['https:$url', 'http:$url'];
  if (url.startsWith('http://')) {
    return [url, 'https://${url.substring(7)}'];
  }
  if (url.startsWith('https://')) {
    return [url, 'http://${url.substring(8)}'];
  }
  return [url];
}

String _resolveUrl(Uri base, String reference) {
  final ref = reference
      .trim()
      .replaceAll('&amp;', '&')
      .replaceAll('&#38;', '&');
  if (ref.startsWith('//')) return '${base.scheme}:$ref';
  final parsed = Uri.tryParse(ref);
  if (parsed != null && parsed.hasScheme) return ref;
  return base.resolve(ref).toString();
}

Map<String, String> _parseAttributes(String tag) {
  final attrs = <String, String>{};
  final re = RegExp(
    r'''([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''',
    caseSensitive: false,
  );
  for (final match in re.allMatches(tag)) {
    final name = match.group(1)!.toLowerCase();
    final value = match.group(2) ?? match.group(3) ?? match.group(4) ?? '';
    attrs[name] = value;
  }
  return attrs;
}

Future<String?> _fetchText(
  Uri uri, {
  Duration timeout = const Duration(seconds: 8),
}) async {
  try {
    final request = await _httpClient.getUrl(uri);
    _applyHeaders(request, 'text/html,application/xhtml+xml,'
        'application/manifest+json,application/json;q=0.9,*/*;q=0.5');
    request.followRedirects = true;
    request.maxRedirects = 5;
    final response = await request.close().timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) return null;

    final buffer = <int>[];
    await for (final chunk in response) {
      buffer.addAll(chunk);
      if (buffer.length > _maxHtmlBytes) break;
    }
    if (buffer.isEmpty) return null;
    try {
      return utf8.decode(buffer, allowMalformed: true);
    } catch (_) {
      return latin1.decode(buffer);
    }
  } catch (_) {
    return null;
  }
}

Future<Uint8List?> _fetchImage(
  String url, {
  Duration timeout = const Duration(seconds: 7),
}) async {
  try {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return null;
    final request = await _httpClient.getUrl(uri);
    _applyHeaders(request, 'image/avif,image/webp,image/apng,image/png,'
        'image/jpeg,image/svg+xml,image/*,*/*;q=0.8');
    request.followRedirects = true;
    request.maxRedirects = 5;
    final response = await request.close().timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) return null;

    final contentType =
        response.headers.value(HttpHeaders.contentTypeHeader) ?? '';
    if (contentType.contains('text/html')) return null;

    final buffer = <int>[];
    await for (final chunk in response) {
      buffer.addAll(chunk);
      if (buffer.length > _maxImageBytes) return null;
    }
    if (buffer.length <= 32) return null;
    return Uint8List.fromList(buffer);
  } catch (_) {
    return null;
  }
}

void _applyHeaders(HttpClientRequest request, String accept) {
  request.headers.set(
    'User-Agent',
    'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 '
    'Radiomat/1.3 (logo resolver)',
  );
  request.headers.set('Accept', accept);
  request.headers.set('Accept-Language', 'de,en;q=0.8');
}

Future<({int width, int height})?> _decodeImageSize(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final size = (width: image.width, height: image.height);
    image.dispose();
    return size;
  } catch (_) {
    return null;
  }
}

Future<int> _imageDimension(Uint8List bytes) async {
  final size = await _decodeImageSize(bytes);
  if (size == null) return 0;
  if (size.width < logoMinDimension || size.height < logoMinDimension) {
    return 0;
  }
  return math.max(size.width, size.height);
}

class _IcyCandidates {
  final bool attempted;
  final List<String> urls;
  final Uri? homepage;

  const _IcyCandidates({
    required this.attempted,
    this.urls = const [],
    this.homepage,
  });
}

Future<_IcyCandidates> _icyCandidates(String streamUrl) async {
  if (_activeIcyChecks >= 2) {
    return const _IcyCandidates(attempted: false);
  }
  final uri = Uri.tryParse(streamUrl);
  if (uri == null || !uri.hasScheme) {
    return const _IcyCandidates(attempted: false);
  }

  _activeIcyChecks++;
  HttpClient? client;
  try {
    client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..badCertificateCallback = (_, _, _) => true;
    final request = await client.getUrl(uri);
    request.headers.set('Icy-MetaData', '1');
    request.headers.set('User-Agent', 'Radiomat/1.3 (Flutter)');
    request.followRedirects = true;
    final response = await request.close().timeout(const Duration(seconds: 5));

    final logo = (response.headers.value('icy-logo') ??
            response.headers.value('icy-logo-url') ??
            '')
        .trim();
    final homepageRaw = (response.headers.value('icy-url') ?? '').trim();

    final urls = <String>[];
    if (logo.isNotEmpty) {
      if (homepageRaw.isNotEmpty) {
        final home = Uri.tryParse(homepageRaw);
        if (home != null && home.hasScheme) {
          urls.add(_resolveUrl(home, logo));
        }
      }
      if (urls.isEmpty) urls.add(logo);
    }

    Uri? homepage;
    if (homepageRaw.isNotEmpty) {
      final parsed = Uri.tryParse(homepageRaw);
      if (parsed != null && parsed.hasScheme) homepage = parsed;
    }

    return _IcyCandidates(
      attempted: true,
      urls: urls,
      homepage: homepage,
    );
  } catch (_) {
    return const _IcyCandidates(attempted: true);
  } finally {
    client?.close(force: true);
    _activeIcyChecks--;
  }
}

/// Einfacher deterministischer FNV-1a-Hash für Cache-Dateinamen.
String _hashKey(String value) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(value)) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

int _cacheWrites = 0;

/// Hält den Platten-Cache klein: Ab 1.200 Dateien werden die ältesten
/// Einträge entfernt, damit der Cache nicht unbegrenzt wächst.
Future<void> _pruneCacheIfNeeded(Directory dir) async {
  _cacheWrites++;
  if (_cacheWrites % 100 != 0) return;
  try {
    final files = <File>[];
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      if (entity.path.endsWith('.img') || entity.path.endsWith('.miss')) {
        files.add(entity);
      }
    }
    if (files.length <= 1200) return;

    final entries = <({File file, DateTime modified})>[];
    for (final file in files) {
      try {
        entries.add((file: file, modified: (await file.stat()).modified));
      } catch (_) {}
    }
    entries.sort((a, b) => a.modified.compareTo(b.modified));
    final removeCount = entries.length - 1000;
    for (var i = 0; i < removeCount; i++) {
      try {
        await entries[i].file.delete();
      } catch (_) {}
    }
  } catch (_) {}
}

Future<Directory?>? _cacheDirFuture;

Future<Directory?> _cacheDirectory() {
  return _cacheDirFuture ??= _createCacheDirectory();
}

Future<Directory?> _createCacheDirectory() async {
  try {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}logo_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  } catch (e) {
    debugPrint('Logo-Cache-Verzeichnis-Fehler: $e');
    _cacheDirFuture = null;
    return null;
  }
}

Future<({Uint8List bytes, DateTime modified})?> _readCachedImage(
  String hash,
) async {
  try {
    final dir = await _cacheDirectory();
    if (dir == null) return null;
    final file = File('${dir.path}${Platform.pathSeparator}$hash.img');
    if (!await file.exists()) return null;
    final stat = await file.stat();
    final bytes = await file.readAsBytes();
    if (bytes.length <= 32) return null;
    return (bytes: bytes, modified: stat.modified);
  } catch (_) {
    return null;
  }
}

Future<void> _writeCachedImage(String hash, Uint8List bytes) async {
  try {
    final dir = await _cacheDirectory();
    if (dir == null) return;
    final target = File('${dir.path}${Platform.pathSeparator}$hash.img');
    final temp = File('${target.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(target.path);
    await _pruneCacheIfNeeded(dir);
  } catch (e) {
    debugPrint('Logo-Cache-Schreibfehler: $e');
  }
}


class _LogoFetchResult {
  final Uint8List? bytes;
  final int dimension;

  const _LogoFetchResult({
    required this.bytes,
    required this.dimension,
  });
}
