import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/image_loader_stub.dart'
    if (dart.library.io) '../../services/image_loader_io.dart';

/// In-Memory-Cache für geladene Senderlogo-Bytes (inkl. Negativ-Cache).
final Map<String, Uint8List?> _logoCache = {};

/// Senderlogo-Widget mit Hybrid-Unterstützung:
/// 1. Eingebettetes Base64-Logo (für eigene Sender)
/// 2. Robuster nativer HTTP-Loader (HTTPS/HTTP-Fallback, Redirects, Domain-Favicon)
/// 3. Web-Fallback über CachedNetworkImage
class Mib2StationLogo extends StatefulWidget {
  final String faviconUrl;
  final String homepageUrl;
  final String streamUrl;
  final String customLogoBase64;
  final double size;

  const Mib2StationLogo({
    super.key,
    required this.faviconUrl,
    this.homepageUrl = '',
    this.streamUrl = '',
    this.customLogoBase64 = '',
    this.size = 48,
  });

  @override
  State<Mib2StationLogo> createState() => _Mib2StationLogoState();
}

class _Mib2StationLogoState extends State<Mib2StationLogo> {
  Uint8List? _bytes;
  bool _loading = false;
  bool _failed = false;

  String get _cacheKey =>
      '${widget.faviconUrl}|${widget.homepageUrl}|${widget.streamUrl}';

  /// Effektive Homepage-URL: eigene Homepage, sonst aus dem Stream-URL
  /// abgeleitete Domain (Domain-Favicon-Fallback bei leerem favicon).
  String get _effectiveHomepage {
    final home = widget.homepageUrl.trim();
    if (home.isNotEmpty) return home;
    final stream = widget.streamUrl.trim();
    if (stream.isNotEmpty) {
      final uri = Uri.tryParse(stream);
      if (uri != null && uri.host.isNotEmpty) {
        return 'https://${uri.host}';
      }
    }
    return '';
  }

  @override
  void initState() {
    super.initState();
    _loadIfNeeded();
  }

  @override
  void didUpdateWidget(covariant Mib2StationLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.faviconUrl != widget.faviconUrl ||
        oldWidget.homepageUrl != widget.homepageUrl ||
        oldWidget.streamUrl != widget.streamUrl ||
        oldWidget.customLogoBase64 != widget.customLogoBase64) {
      _bytes = null;
      _failed = false;
      _loadIfNeeded();
    }
  }

  Future<void> _loadIfNeeded() async {
    if (widget.customLogoBase64.isNotEmpty) return;

    final url = widget.faviconUrl.trim();
    final home = _effectiveHomepage;
    if ((url.isEmpty && home.isEmpty) || kIsWeb) return;

    if (_logoCache.containsKey(_cacheKey)) {
      final cached = _logoCache[_cacheKey];
      setState(() {
        _bytes = cached;
        _failed = cached == null;
        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _failed = false;
    });

    final loaded = await fetchImageBytesNative(url, homepageUrl: home);
    if (_logoCache.length > 400) {
      _logoCache.clear();
    }
    _logoCache[_cacheKey] = loaded;

    if (!mounted) return;
    setState(() {
      _bytes = loaded;
      _failed = loaded == null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // 1. Eingebettetes Base64-Logo (eigene Sender)
    if (widget.customLogoBase64.isNotEmpty) {
      try {
        final decoded = base64Decode(widget.customLogoBase64);
        return Container(
          width: widget.size,
          height: widget.size,
          color: const Color(0xFF1F1F1F),
          padding: EdgeInsets.all(widget.size * 0.05),
          child: Image.memory(
            decoded,
            width: widget.size,
            height: widget.size,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => _fallbackIcon(),
          ),
        );
      } catch (_) {}
    }

    final url = widget.faviconUrl.trim();
    final home = _effectiveHomepage;
    if ((url.isEmpty && home.isEmpty) || _failed) {
      return _fallbackIcon();
    }

    if (kIsWeb) {
      String webUrl = url;
      if (webUrl.isEmpty && home.isNotEmpty) {
        final uri = Uri.tryParse(home);
        if (uri != null && uri.host.isNotEmpty) {
          webUrl = 'https://${uri.host}/favicon.ico';
        }
      }
      if (webUrl.isEmpty) return _fallbackIcon();
      final safeUrl =
          webUrl.startsWith('http://') ? 'https://${webUrl.substring(7)}' : webUrl;
      return CachedNetworkImage(
        imageUrl: safeUrl,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.contain,
        placeholder: (context, _) => _loadingPlaceholder(),
        errorWidget: (context, _, _) => _fallbackIcon(),
      );
    }

    if (_loading) {
      return _loadingPlaceholder();
    }

    if (_bytes != null) {
      return Container(
        width: widget.size,
        height: widget.size,
        color: const Color(0xFF1F1F1F),
        padding: EdgeInsets.all(widget.size * 0.05),
        child: Image.memory(
          _bytes!,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => _fallbackIcon(),
        ),
      );
    }

    return _fallbackIcon();
  }

  Widget _fallbackIcon() {
    return Container(
      width: widget.size,
      height: widget.size,
      color: const Color(0xFF333333),
      child: Icon(
        Icons.radio_rounded,
        color: Colors.grey.shade600,
        size: widget.size * 0.5,
      ),
    );
  }

  Widget _loadingPlaceholder() {
    return Container(
      width: widget.size,
      height: widget.size,
      color: const Color(0xFF2B2B2B),
      child: Center(
        child: SizedBox(
          width: widget.size * 0.28,
          height: widget.size * 0.28,
          child: const CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.grey,
          ),
        ),
      ),
    );
  }
}
