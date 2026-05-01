import 'package:flutter/material.dart';

class HeartDisplay extends StatelessWidget {
  final int hearts;
  final int maxHearts;

  const HeartDisplay({
    super.key,
    required this.hearts,
    this.maxHearts = 5,
  });

  @override
  Widget build(BuildContext context) {
    final Color activeHeartColor = const Color(0xFFE11D48); // Rose 600
    final Color inactiveHeartColor = Colors.grey.shade300;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.grey.shade100, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(maxHearts, (index) {
          final bool isActive = index < hearts;

          return Padding(
            padding: EdgeInsets.only(right: index < maxHearts - 1 ? 4.0 : 0),
            child: Icon(
              isActive ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isActive ? activeHeartColor : inactiveHeartColor,
              size: 20,
              // Adds a subtle glow to active hearts
              shadows: isActive
                  ? [
                Shadow(
                  color: activeHeartColor.withOpacity(0.4),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                )
              ]
                  : null,
            ),
          );
        }),
      ),
    );
  }
}