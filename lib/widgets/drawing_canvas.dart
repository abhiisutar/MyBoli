import 'package:flutter/material.dart';

class DrawingCanvas extends StatefulWidget {
  final Color penColor;
  final double strokeWidth;
  final VoidCallback? onClear;
  final ValueChanged<List<Offset>>? onStrokeComplete;
  final VoidCallback? onStrokeStart;
  final bool enabled;
  final List<List<Offset>>? externalStrokes;

  const DrawingCanvas({
    super.key,
    this.penColor = Colors.black,
    this.strokeWidth = 5.0,
    this.onClear,
    this.onStrokeComplete,
    this.onStrokeStart,
    this.enabled = true,
    this.externalStrokes,
  });

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends State<DrawingCanvas> {
  List<List<Offset>> _strokes = [];
  List<Offset>? _currentStroke;
  Offset? _lastPoint;

  List<List<List<Offset>>> _history = [];
  int _historyIndex = -1;

  @override
  void initState() {
    super.initState();
    if (widget.externalStrokes != null) {
      _strokes = List.from(widget.externalStrokes!);
    }
  }

  @override
  void didUpdateWidget(DrawingCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.externalStrokes != oldWidget.externalStrokes && widget.externalStrokes != null) {
      setState(() {
        _strokes = List.from(widget.externalStrokes!);
      });
    }
  }

  void _saveToHistory() {
    List<List<Offset>> copy = _strokes.map((stroke) => List<Offset>.from(stroke)).toList();
    if (_historyIndex < _history.length - 1) {
      _history = _history.sublist(0, _historyIndex + 1);
    }
    _history.add(copy);
    _historyIndex = _history.length - 1;
    if (_history.length > 20) _history.removeAt(0);
  }

  void clearCanvas() {
    setState(() {
      _strokes.clear();
      _currentStroke = null;
      _lastPoint = null;
    });
    _saveToHistory();
    widget.onClear?.call();
  }

  void undo() {
    if (_historyIndex > 0) {
      setState(() {
        _historyIndex--;
        _strokes = _history[_historyIndex].map((stroke) => List<Offset>.from(stroke)).toList();
        _currentStroke = null;
        _lastPoint = null;
      });
    }
  }

  void redo() {
    if (_historyIndex < _history.length - 1) {
      setState(() {
        _historyIndex++;
        _strokes = _history[_historyIndex].map((stroke) => List<Offset>.from(stroke)).toList();
        _currentStroke = null;
        _lastPoint = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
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
              setState(() {
                if (_currentStroke != null && _currentStroke!.isNotEmpty) {
                  final strokeCopy = List<Offset>.from(_currentStroke!);
                  _strokes.add(strokeCopy);
                  widget.onStrokeComplete?.call(strokeCopy);
                  _saveToHistory();
                  _currentStroke = null;
                  _lastPoint = null;
                }
              });
            },
            child: Container(
              color: Colors.white,
              child: CustomPaint(
                painter: _DrawingPainter(
                  strokes: _strokes,
                  currentStroke: _currentStroke,
                  penColor: widget.penColor,
                  strokeWidth: widget.strokeWidth,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildActionButton(Icons.delete_sweep, 'Clear', Colors.red, clearCanvas),
              _buildActionButton(Icons.undo, 'Undo', Colors.orange, undo),
              _buildActionButton(Icons.redo, 'Redo', Colors.orange, redo),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton(IconData icon, String label, Color color, VoidCallback onPressed) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: color.withOpacity(0.1),
        foregroundColor: color,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}

class _DrawingPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final List<Offset>? currentStroke;
  final Color penColor;
  final double strokeWidth;

  _DrawingPainter({required this.strokes, this.currentStroke, required this.penColor, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = penColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      _drawStroke(canvas, stroke, paint);
    }
    if (currentStroke != null && currentStroke!.isNotEmpty) {
      _drawStroke(canvas, currentStroke!, paint);
    }
  }

  void _drawStroke(Canvas canvas, List<Offset> points, Paint paint) {
    for (int i = 0; i < points.length - 1; i++) {
      canvas.drawLine(points[i], points[i + 1], paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DrawingPainter oldDelegate) {
    return oldDelegate.strokes != strokes || oldDelegate.currentStroke != currentStroke;
  }
}