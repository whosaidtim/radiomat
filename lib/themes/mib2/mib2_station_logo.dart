import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

/// Senderlogo-Widget mit Fallback-Icon.
/// Verwendet cached_network_image für performantes Caching.
class Mib2StationLogo extends StatelessWidget {
  final String faviconUrl;
  final double size;

  const Mib2StationLogo({
    super.key,
    required this.faviconUrl,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context) {
    if (faviconUrl.isEmpty) {
      return _fallbackIcon();
    }

    return CachedNetworkImage(
      imageUrl: faviconUrl,
      width: size,
      height: size,
      fit: BoxFit.cover,
      placeholder: (context, url) => _loadingPlaceholder(),
      errorWidget: (context, url, error) => _fallbackIcon(),
    );
  }

  Widget _fallbackIcon() {
    return Container(
      width: size,
      height: size,
      color: const Color(0xFF333333),
      child: Icon(
        Icons.radio,
        color: Colors.grey.shade600,
        size: size * 0.5,
      ),
    );
  }

  Widget _loadingPlaceholder() {
    return Container(
      width: size,
      height: size,
      color: const Color(0xFF333333),
      child: Center(
        child: SizedBox(
          width: size * 0.3,
          height: size * 0.3,
          child: const CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.grey,
          ),
        ),
      ),
    );
  }
}
