import 'dart:math';
import 'package:flutter/material.dart';

class LetterRecognizer {
  // Compare drawn stroke with a template letter
  static double compareWithTemplate(
      List<Offset> drawnStroke,
      List<Offset> templateStroke,
      ) {
    if (drawnStroke.isEmpty || templateStroke.isEmpty) return 0.0;

    // Normalize both strokes to same scale
    final normalizedDrawn = _normalizeStroke(drawnStroke);
    final normalizedTemplate = _normalizeStroke(templateStroke);

    // Calculate similarity (lower is better)
    double totalDistance = 0.0;
    final minLength = min(normalizedDrawn.length, normalizedTemplate.length);

    for (int i = 0; i < minLength; i++) {
      totalDistance += (normalizedDrawn[i] - normalizedTemplate[i]).distance;
    }

    // Add penalty for length difference
    totalDistance += (normalizedDrawn.length - normalizedTemplate.length).abs() * 5.0;

    // Return similarity score (0 to 1)
    return max(0.0, 1.0 - (totalDistance / 100.0));
  }

  static List<Offset> _normalizeStroke(List<Offset> stroke) {
    if (stroke.isEmpty) return [];

    // Find bounds
    double minX = stroke[0].dx, maxX = stroke[0].dx;
    double minY = stroke[0].dy, maxY = stroke[0].dy;

    for (final point in stroke) {
      minX = min(minX, point.dx);
      maxX = max(maxX, point.dx);
      minY = min(minY, point.dy);
      maxY = max(maxY, point.dy);
    }

    final width = maxX - minX;
    final height = maxY - minY;
    final scale = max(width, height);

    // Resample to fixed number of points
    final resampled = _resampleStroke(stroke, 64);

    // Normalize and center
    return resampled.map((point) => Offset(
      (point.dx - minX) / scale,
      (point.dy - minY) / scale,
    )).toList();
  }

  static List<Offset> _resampleStroke(List<Offset> stroke, int targetCount) {
    if (stroke.length <= 1) return List.filled(targetCount, stroke.firstOrNull ?? Offset.zero);

    final totalLength = _getStrokeLength(stroke);
    final segmentLength = totalLength / (targetCount - 1);

    final result = <Offset>[stroke.first];
    var currentLength = 0.0;
    var currentIndex = 0;

    for (int i = 1; i < targetCount - 1 && currentIndex < stroke.length - 1; i++) {
      final targetLength = i * segmentLength;

      while (currentIndex < stroke.length - 1 && currentLength < targetLength) {
        final segment = (stroke[currentIndex + 1] - stroke[currentIndex]).distance;
        currentLength += segment;
        currentIndex++;
      }

      if (currentIndex >= stroke.length) break;

      final excess = currentLength - targetLength;
      final ratio = 1 - (excess / (stroke[currentIndex] - stroke[currentIndex - 1]).distance);
      result.add(Offset.lerp(stroke[currentIndex - 1], stroke[currentIndex], ratio)!);
    }

    result.add(stroke.last);

    // Pad if needed
    while (result.length < targetCount) {
      result.add(stroke.last);
    }

    return result;
  }

  static double _getStrokeLength(List<Offset> stroke) {
    double length = 0.0;
    for (int i = 0; i < stroke.length - 1; i++) {
      length += (stroke[i + 1] - stroke[i]).distance;
    }
    return length;
  }
}