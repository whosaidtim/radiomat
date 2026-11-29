import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/image_loader_stub.dart'
    if (dart.library.io) '../../services/image_loader_io.dart';

/// Einfacher In-Memory-Cache für geladene Senderlogo-Bytes (reduziert Flackern).
final Map<String, Uint8List?> _logoCache = {};

/// Senderlogo-Widget mit robustem Loader (HTTPS-Upgrade, Redirects & SSL-Toleranz)
/// sowie sauberem Fallback-Icon.
class Mib2StationLogo extends StatefulWidget {
  final String faviconUrl;
  final double size;

  const Mib2StationLogo({
    super.key,
    required this.faviconUrl,
    this.size = 48,
  });

  @override
  State<Mib2StationLogo> createState() => _Mib2StationLogoState();
}

class _Mib2StationLogoState extends State<Mib2StationLogo> {
  Uint8List? _bytes;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadIfNative();
  }

  @override
  void didUpdateWidget(covariant Mib2StationLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.faviconUrl != widget.faviconUrl) {
      _bytes = null;
      _failed = false;
      _loadIfNative();
    }
  }

  Future<void> _loadIfNative() async {
    final url = widget.faviconUrl.trim();
    if (url.isEmpty || kIsWeb) return;

    if (_logoCache.containsKey(url)) {
      final cached = _logoCache[url];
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

    final loaded = await fetchImageBytesNative(url);
    if (_logoCache.length > 300) {
      _logoCache.clear();
    }
    _logoCache[url] = loaded;

    if (!mounted) return;
    setState(() {
      _bytes = loaded;
      _failed = loaded == null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.faviconUrl.trim();
    if (url.isEmpty || _failed) {
      return _fallbackIcon();
    }

    if (kIsWeb) {
      final safeUrl =
          url.startsWith('http://') ? 'https://${url.substring(7)}' : url;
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
        padding: EdgeInsets.all(widget.size * 0.06),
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
