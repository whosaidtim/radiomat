import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/ambient_provider.dart';

/// Pagination-Punkte im MIB2-Stil unter den Favoriten-Kacheln.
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

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(pageCount, (i) {
        final isActive = i == currentPage;
        return GestureDetector(
          onTap: () => onDotTap?.call(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: isActive ? 10 : 7,
            height: isActive ? 10 : 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive
                  ? ambient.colors.accent
                  : Colors.grey.shade700,
            ),
          ),
        );
      }),
    );
  }
}
