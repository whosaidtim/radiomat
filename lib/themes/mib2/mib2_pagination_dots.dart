import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/ambient_provider.dart';

/// Pagination-Punkte im MIB2-Stil unter den Favoriten-Kacheln.
/// Skaliert proportional für Desktop- und Touch-Bedienung.
class Mib2PaginationDots extends StatelessWidget {
  final int pageCount;
  final int currentPage;
  final void Function(int)? onDotTap;

  const Mib2PaginationDots({
    super.key,
    required this.pageCount,
    required this.currentPage,
    this.onDotTap,
  });

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isLarge = screenWidth >= 700;

    final activeSize = isLarge ? 14.0 : 11.0;
    final inactiveSize = isLarge ? 10.0 : 8.0;
    final horizontalMargin = isLarge ? 7.0 : 5.0;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(pageCount, (i) {
        final isActive = i == currentPage;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onDotTap?.call(i),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalMargin,
              vertical: 6,
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: isActive ? activeSize : inactiveSize,
              height: isActive ? activeSize : inactiveSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isActive
                    ? ambient.colors.accent
                    : Colors.grey.shade700,
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: ambient.colors.accent.withAlpha(110),
                          blurRadius: 6,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
        );
      }),
    );
  }
}
