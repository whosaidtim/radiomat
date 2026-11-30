import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../services/image_loader_io.dart';

/// In-Memory-Cache für geladene Senderlogo-Bytes (inkl. Negativ-Cache).
final Map<String, Uint8List?> _logoCache = {};

/// Senderlogo-Widget mit Hybrid-Unterstützung:
/// 1. Eingebettetes Base64-Logo (für eigene Sender)
/// 2. Robuster nativer HTTP-Loader (HTTPS/HTTP-Fallback, Redirects, Domain-Favicon)
/// Bei leerem favicon wird auf die Domain der Stream-URL oder der Homepage ausgewichen.
/// Alle Logos werden konsistent quadratisch mit abgerundeten Ecken dargestellt
/// (BoxFit.cover, damit runde Logos die Fläche ausfüllen und nicht drum herum stehen).
/// Optional: Individuelles BorderRadius (in px, 0 = eckig, maximal 50 = stark abgerundet).
/// Wird per [effectiveBorderRadius] aus [CustomStationsService] ermittelt, falls
/// keine eigene Überschreibung vorliegt.
class Mib2StationLogo extends StatefulWidget {
  final String faviconUrl;
  final String homepageUrl;
  final String streamUrl;
  final String customLogoBase64;
  final double size;
  final int borderRadius;

  const Mib2StationLogo({
    super.key,
    required this.faviconUrl,
    this.homepageUrl = '',
    this.streamUrl = '',
    this.customLogoBase64 = '',
    this.size = 48,
    this.borderRadius = 0,
  });

  /// Mindestauflösung für geladene Logos (in px).
  static const double minLogoSize = 500;

  /// Unter dieser Bildbreite/Höhe wird ein Favicon als zu klein angesehen
  /// und stattdessen das Fallback-Icon angezeigt.
  static const double tooSmallThreshold = 200;

  @override
  State<Mib2StationLogo> createState() => _Mib2StationLogoState();
}

class _Mib2StationLogoState extends State<Mib2StationLogo> {
  Uint8List? _bytes;
  Uint8List? _customLogoBytes;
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
    _decodeCustomLogo();
    _loadIfNeeded();
  }

  @override
  void didUpdateWidget(covariant Mib2StationLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.faviconUrl != widget.faviconUrl ||
        oldWidget.homepageUrl != widget.homepageUrl ||
        oldWidget.streamUrl != widget.streamUrl ||
        oldWidget.customLogoBase64 != widget.customLogoBase64 ||
        oldWidget.borderRadius != widget.borderRadius) {
      _decodeCustomLogo();
      _bytes = null;
      _failed = false;
      _loadIfNeeded();
    }
  }

  /// Dekodiert das Base64-Logo nur einmal pro Änderung. Ein erneutes
  /// Dekodieren bei jedem Build (z. B. während der Leisten-Animation) würde
  /// neue Bytes-Instanzen erzeugen und das Logo sichtbar neu laden/flackern.
  void _decodeCustomLogo() {
    if (widget.customLogoBase64.isEmpty) {
      _customLogoBytes = null;
      return;
    }
    try {
      _customLogoBytes = base64Decode(widget.customLogoBase64);
    } catch (_) {
      _customLogoBytes = null;
    }
  }

  Future<void> _loadIfNeeded() async {
    if (widget.customLogoBase64.isNotEmpty) return;

    final url = widget.faviconUrl.trim();
    final home = _effectiveHomepage;
    if (url.isEmpty && home.isEmpty) return;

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

    // Prüfe Bildgröße: Zu kleine Bilder werden nicht akzeptiert, um
    // unscharfe Hochskalierungen kleiner Favicons zu vermeiden.
    Uint8List? usableBytes;
    if (loaded != null) {
      try {
        final codec = await ui.instantiateImageCodec(loaded);
        final frame = await codec.getNextFrame();
        final img = frame.image;
        if (img.width >= Mib2StationLogo.tooSmallThreshold.round() &&
            img.height >= Mib2StationLogo.tooSmallThreshold.round()) {
          usableBytes = loaded;
        }
        img.dispose();
      } catch (_) {
        usableBytes = null;
      }
    }

    _logoCache[_cacheKey] = usableBytes;

    if (!mounted) return;
    setState(() {
      _bytes = usableBytes;
      _failed = usableBytes == null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // 1. Eingebettetes Base64-Logo (eigene Sender)
    if (_customLogoBytes != null) {
      return _buildLogoImage(
        Image.memory(
          _customLogoBytes!,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }

    final url = widget.faviconUrl.trim();
    final home = _effectiveHomepage;
    if ((url.isEmpty && home.isEmpty) || _failed) {
      return _fallbackIcon();
    }

    if (_loading) {
      return _loadingPlaceholder();
    }

    if (_bytes != null) {
      return _buildLogoImage(
        Image.memory(
          _bytes!,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }

    return _fallbackIcon();
  }

  /// Baut die Logo-Anzeige konsistent quadratisch mit abgerundeten Ecken.
  /// BoxFit.cover sorgt dafür, dass runde Logos die Fläche ausfüllen
  /// und nicht drum herum stehen.
  /// Der [borderRadius] wird in px angegeben und auf 0 bis 50 begrenzt.
  Widget _buildLogoImage(Widget child) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius.toDouble().clamp(0, 50)),
      child: Container(
        width: widget.size,
        height: widget.size,
        color: const Color(0xFF1F1F1F),
        child: child,
      ),
    );
  }

  Widget _fallbackIcon() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius.toDouble().clamp(0, 50)),
      child: Container(
        width: widget.size,
        height: widget.size,
        color: const Color(0xFF333333),
        child: Icon(
          Icons.radio_rounded,
          color: Colors.grey.shade600,
          size: widget.size * 0.5,
        ),
      ),
    );
  }

  Widget _loadingPlaceholder() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius.toDouble().clamp(0, 50)),
      child: Container(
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
      ),
    );
  }
}
