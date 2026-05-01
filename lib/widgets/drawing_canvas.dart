import 'package:flutter/material.dart';

class DrawingCanvas extends StatefulWidget {
  final Color penColor;
  final double strokeWidth;
  final ValueChanged<List<Offset>>? onStrokeComplete;
  final VoidCallback? onStrokeStart;
  final bool enabled;
  final List<List<Offset>>? externalStrokes;

  const DrawingCanvas({
    super.key,
    this.penColor = Colors.black,
    this.strokeWidth = 5.0,
    this.onStrokeComplete,
    this.onStrokeStart,
    this.enabled = true,
    this.externalStrokes,
  });

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends State<DrawingCanvas> {
  List<Offset>? _currentStroke;
  Offset? _lastPoint;

  @override
  Widget build(BuildContext context) {
    // Return JUST the gesture detector and canvas.
    // No more buttons here—the parent screen handles the UI!
    return GestureDetector(
      onPanStart: !widget.enabled ? null : (details) {
        widget.onStrokeStart?.call();
        setState(() {
          _currentStroke = [details.localPosition];
          _lastPoint = details.localPosition;
        });
      },
      onPanUpdate: !widget.enabled ? null : (details) {
        // Update stroke points in real time – this triggers a repaint
        setState(() {
          if (_lastPoint != null) {
            final distance = (details.localPosition - _lastPoint!).distance;
            // Interpolate points if moving too fast to keep lines smooth
            if (distance > 3) {
              final steps = (distance / 3).ceil();
              for (int i = 1; i <= steps; i++) {
                final t = i / steps;
                final interpolated = Offset(
                  _lastPoint!.dx + (details.localPosition.dx - _lastPoint!.dx) * t,
                  _lastPoint!.dy + (details.localPosition.dy - _lastPoint!.dy) * t,
                );
                _currentStroke?.add(interpolated);
              }
            } else {
              _currentStroke?.add(details.localPosition);
            }
          } else {
            _currentStroke?.add(details.localPosition);
          }
          _lastPoint = details.localPosition;
        });
      },
      onPanEnd: !widget.enabled ? null : (details) {
        if (_currentStroke != null && _currentStroke!.isNotEmpty) {
          final strokeCopy = List<Offset>.from(_currentStroke!);
          // Pass the finished stroke back up to the parent screen
          widget.onStrokeComplete?.call(strokeCopy);
        }

        // Reset current stroke
        setState(() {
          _currentStroke = null;
          _lastPoint = null;
        });
      },
      child: Container(
        color: Colors.transparent, // Let the parent's white background show through
        width: double.infinity,
        height: double.infinity,
        child: CustomPaint(
          painter: _DrawingPainter(
            // Use the parent's stroke history, or an empty list if null
            strokes: widget.externalStrokes ?? [],
            currentStroke: _currentStroke,
            penColor: widget.penColor,
            strokeWidth: widget.strokeWidth,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _DrawingPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final List<Offset>? currentStroke;
  final Color penColor;
  final double strokeWidth;

  _DrawingPainter({
    required this.strokes,
    this.currentStroke,
    required this.penColor,
    required this.strokeWidth
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = penColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // Draw all saved strokes
    for (final stroke in strokes) {
      _drawStroke(canvas, stroke, paint);
    }

    // Draw the stroke currently being actively drawn
    if (currentStroke != null && currentStroke!.isNotEmpty) {
      _drawStroke(canvas, currentStroke!, paint);
    }
  }

  void _drawStroke(Canvas canvas, List<Offset> points, Paint paint) {
    // If it's just a single tap (dot), draw a circle so it actually shows up
    if (points.length == 1) {
      canvas.drawCircle(points.first, strokeWidth / 2, paint..style = PaintingStyle.fill);
      paint.style = PaintingStyle.stroke; // Reset style
      return;
    }

    // Draw continuous lines
    for (int i = 0; i < points.length - 1; i++) {
      canvas.drawLine(points[i], points[i + 1], paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DrawingPainter oldDelegate) {
    return oldDelegate.strokes != strokes || oldDelegate.currentStroke != currentStroke;
  }
}