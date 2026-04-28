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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(maxHearts, (index) {
        return Icon(
          index < hearts ? Icons.favorite : Icons.favorite_border,
          color: Colors.red,
          size: 20,
        );
      }),
    );
  }
}