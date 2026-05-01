import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart' as mlkit;
import 'package:flutter_tts/flutter_tts.dart';
import '../widgets/drawing_canvas.dart';
import '../../l10n/app_localizations.dart';

class LetterWritingScreen extends StatefulWidget {
  final String letter;
  final String targetLetter;
  final String languageCode;
  final VoidCallback onComplete;

  const LetterWritingScreen({
    super.key,
    required this.letter,
    required this.targetLetter,
    required this.languageCode,
    required this.onComplete,
  });

  @override
  State<LetterWritingScreen> createState() => _LetterWritingScreenState();
}

class _LetterWritingScreenState extends State<LetterWritingScreen> {
  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  mlkit.DigitalInkRecognizer? _recognizer;
  mlkit.DigitalInkRecognizerModelManager? _modelManager;
  bool _isRecognizing = false;
  bool _showResult = false;
  bool _isCorrect = false;
  double _confidence = 0.0;
  String _recognizedText = "";
  bool _isDrawing = false;
  bool _modelReady = false;
  String _modelStatus = "Checking...";

  List<List<Offset>> _allStrokes = [];
  List<List<Offset>> _redoStrokes = []; // Added for Redo functionality
  int _strokeCount = 0;

  late FlutterTts _flutterTts;
  bool _isSpeaking = false;
  bool _initializing = false;
  Timer? _strokeTimer;

  @override
  void initState() {
    super.initState();
    _initTts();
    _initRecognizer();
  }

  Future<void> _initTts() async {
    _flutterTts = FlutterTts();
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setSpeechRate(0.45);
    await _flutterTts.setPitch(1.0);
    await _setTtsLanguage();

    _flutterTts.setCompletionHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });

    _flutterTts.setErrorHandler((msg) {
      print("TTS Error: $msg");
      if (mounted) setState(() => _isSpeaking = false);
    });
  }

  Future<void> _setTtsLanguage() async {
    final Map<String, String> ttsLanguages = {
      'hi': 'hi-IN', 'mr': 'hi-IN', 'ta': 'ta-IN', 'te': 'te-IN',
      'kn': 'kn-IN', 'ml': 'ml-IN', 'bn': 'bn-IN', 'gu': 'gu-IN',
      'pa': 'pa-IN', 'or': 'or-IN', 'en': 'en-US',
    };
    final ttsLang = ttsLanguages[widget.languageCode] ?? 'en-US';
    await _flutterTts.setLanguage(ttsLang);
  }

  Future<void> _speakLetter() async {
    if (_isSpeaking) {
      await _flutterTts.stop();
      setState(() => _isSpeaking = false);
      return;
    }
    setState(() => _isSpeaking = true);
    await _flutterTts.speak(widget.letter);
  }

  Future<void> _initRecognizer() async {
    if (_initializing || _modelReady) return;
    _initializing = true;

    final Map<String, String> mlKitLanguages = {
      'hi': 'hi', 'mr': 'hi', 'ta': 'ta', 'te': 'te',
      'kn': 'kn', 'ml': 'ml', 'bn': 'bn', 'gu': 'gu',
      'pa': 'pa', 'or': 'or', 'en': 'en',
    };
    final mlLang = mlKitLanguages[widget.languageCode] ?? 'en';

    try {
      setState(() => _modelStatus = "Initializing ML Kit...");
      _modelManager = mlkit.DigitalInkRecognizerModelManager();
      setState(() => _modelStatus = "Checking if model is downloaded...");

      bool isDownloaded = false;
      try {
        isDownloaded = await _modelManager!.isModelDownloaded(mlLang);
      } catch (e) {
        print("⚠️ Could not check model status: $e");
      }

      if (!isDownloaded) {
        setState(() => _modelStatus = "Downloading model for ${widget.languageCode}...");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Downloading ${widget.languageCode} handwriting model...'),
              backgroundColor: _primaryColor,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              duration: const Duration(seconds: 3),
            ),
          );
        }
        final success = await _modelManager!.downloadModel(mlLang, isWifiRequired: false);
        if (!success) throw Exception("Download failed for $mlLang");
      }

      setState(() => _modelStatus = "Initializing recognizer...");
      _recognizer = mlkit.DigitalInkRecognizer(languageCode: mlLang);
      if (mounted) {
        setState(() {
          _modelReady = true;
          _modelStatus = "";
        });
      }
    } catch (e) {
      setState(() {
        _modelReady = false;
        _modelStatus = "Failed to load model";
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load language model: ${e.toString().substring(0, 100)}'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      _initializing = false;
    }
  }

  List<mlkit.StrokePoint> _convertToStrokePoints(List<Offset> points) {
    List<mlkit.StrokePoint> strokePoints = [];
    for (int i = 0; i < points.length; i++) {
      strokePoints.add(mlkit.StrokePoint(x: points[i].dx, y: points[i].dy, t: i * 10));
    }
    return strokePoints;
  }

  mlkit.Ink _createInkFromAllStrokes() {
    final ink = mlkit.Ink();
    for (final strokePoints in _allStrokes) {
      final stroke = mlkit.Stroke();
      stroke.points.addAll(_convertToStrokePoints(strokePoints));
      ink.strokes.add(stroke);
    }
    return ink;
  }

  void _onStrokeComplete(List<Offset> stroke) {
    if (_strokeTimer?.isActive ?? false) _strokeTimer?.cancel();
    _strokeTimer = Timer(const Duration(milliseconds: 100), () {
      setState(() {
        _allStrokes.add(List.from(stroke));
        _redoStrokes.clear(); // Clear redo history on new stroke
        _strokeCount++;
        _isDrawing = false;
      });
    });
  }

  void _onStrokeStart() {
    setState(() {
      _isDrawing = true;
      _showResult = false;
      _recognizedText = "";
    });
  }

  Future<void> _checkLetter() async {
    if (!_modelReady || _recognizer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Model loading, please wait...'),
          backgroundColor: Colors.orange.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (_allStrokes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please draw the letter first!'),
          backgroundColor: Colors.orange.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isRecognizing = true);
    try {
      final ink = _createInkFromAllStrokes();
      final result = await _recognizer!.recognize(ink);
      if (result.isNotEmpty && mounted) {
        final topMatch = result.first;
        final isMatch = topMatch.text == widget.targetLetter || topMatch.text.toLowerCase() == widget.targetLetter.toLowerCase();
        double score = topMatch.score / 100.0;
        if (score == 0.0 && isMatch) score = 0.85; // Fallback heuristic
        setState(() {
          _recognizedText = topMatch.text;
          _confidence = score;
          _isCorrect = isMatch && score > 0.65;
          _showResult = true;
          _isRecognizing = false;
        });
      } else {
        setState(() {
          _showResult = true;
          _isCorrect = false;
          _confidence = 0.0;
          _isRecognizing = false;
          _recognizedText = "?";
        });
      }
    } catch (e) {
      setState(() {
        _isRecognizing = false;
        _showResult = true;
        _isCorrect = false;
      });
    }
  }

  void _clearDrawing() {
    setState(() {
      _allStrokes.clear();
      _redoStrokes.clear();
      _strokeCount = 0;
      _showResult = false;
      _isCorrect = false;
      _confidence = 0.0;
      _recognizedText = "";
    });
  }

  void _undoLastStroke() {
    setState(() {
      if (_allStrokes.isNotEmpty) {
        _redoStrokes.add(_allStrokes.removeLast());
        _strokeCount--;
      }
    });
  }

  void _redoLastStroke() {
    setState(() {
      if (_redoStrokes.isNotEmpty) {
        _allStrokes.add(_redoStrokes.removeLast());
        _strokeCount++;
      }
    });
  }

  void _retryDownload() {
    setState(() {
      _modelReady = false;
      _modelStatus = "Retrying download...";
    });
    _initRecognizer();
  }

  @override
  void dispose() {
    _strokeTimer?.cancel();
    _recognizer?.close();
    _flutterTts.stop();
    super.dispose();
  }

  // Helper for the bottom canvas tools
  Widget _buildCanvasTool({required IconData icon, required String label, required VoidCallback? onTap, required Color color}) {
    final bool isEnabled = onTap != null;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0), // Gaps between buttons
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: isEnabled ? color.withOpacity(0.1) : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: isEnabled ? color : Colors.grey.shade400),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isEnabled ? color : Colors.grey.shade400
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: Text(
            '${t?.write ?? 'Write'} "${widget.targetLetter}"',
            style: TextStyle(color: _textColor, fontWeight: FontWeight.w800, letterSpacing: -0.5)
        ),
        backgroundColor: _surfaceColor,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
        iconTheme: IconThemeData(color: _textColor),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Target Letter Header Card
          Container(
            margin: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 16, offset: const Offset(0, 8))
              ],
            ),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                  child: Center(
                    child: Column(
                      children: [
                        Text(
                            t?.writeThisLetter ?? 'Write this letter:',
                            style: TextStyle(color: _textMutedColor, fontSize: 16, fontWeight: FontWeight.w600)
                        ),
                        const SizedBox(height: 8),
                        Text(
                            widget.letter,
                            style: TextStyle(
                              fontSize: 76,
                              fontWeight: FontWeight.bold,
                              color: _textColor,
                              height: 1.1,
                            )
                        ),
                        if (!_modelReady && _modelStatus.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 12),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.orange.shade200)
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.orange.shade700)),
                                const SizedBox(width: 10),
                                Text(_modelStatus, style: TextStyle(color: Colors.orange.shade800, fontSize: 13, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        if (!_modelReady && _modelStatus.contains("Failed"))
                          TextButton(
                              onPressed: _retryDownload,
                              child: const Text('Retry Download', style: TextStyle(fontWeight: FontWeight.bold))
                          ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 16,
                  right: 16,
                  child: Material(
                    color: _primaryColor.withOpacity(0.1),
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: _speakLetter,
                      customBorder: const CircleBorder(),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Icon(
                            _isSpeaking ? Icons.stop_rounded : Icons.volume_up_rounded,
                            color: _primaryColor,
                            size: 24
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Drawing Canvas Card
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 8))
                ],
                border: Border.all(color: Colors.grey.shade200, width: 2),
              ),
              child: Column(
                children: [
                  // The Canvas Space
                  Expanded(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                      child: DrawingCanvas(
                        penColor: _textColor,
                        strokeWidth: 10.0,
                        enabled: _modelReady && !_showResult,
                        externalStrokes: _allStrokes,
                        onStrokeStart: _onStrokeStart,
                        onStrokeComplete: _onStrokeComplete,
                      ),
                    ),
                  ),

                  // Canvas Tools (Clear, Undo, Redo)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: _backgroundColor,
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
                      border: Border(top: BorderSide(color: Colors.grey.shade200, width: 2)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildCanvasTool(
                          icon: Icons.delete_outline_rounded,
                          label: "Clear",
                          color: Colors.red.shade600,
                          onTap: _allStrokes.isEmpty ? null : _clearDrawing,
                        ),
                        _buildCanvasTool(
                          icon: Icons.undo_rounded,
                          label: "Undo",
                          color: Colors.orange.shade700,
                          onTap: _allStrokes.isEmpty ? null : _undoLastStroke,
                        ),
                        _buildCanvasTool(
                          icon: Icons.redo_rounded,
                          label: "Redo",
                          color: Colors.blue.shade600,
                          onTap: _redoStrokes.isEmpty ? null : _redoLastStroke,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Action / Feedback Area
          Container(
            padding: const EdgeInsets.all(20),
            child: !_showResult
            // Default Check Button
                ? SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _strokeCount == 0 || _isRecognizing || !_modelReady ? null : _checkLetter,
                icon: _isRecognizing
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_rounded, size: 24),
                label: Text(
                    _isRecognizing ? 'Checking...' : 'Check Letter',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 0.5)
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  disabledBackgroundColor: _primaryColor.withOpacity(0.5),
                ),
              ),
            )
            // Result Feedback Box
                : Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _isCorrect ? Colors.green.shade50 : Colors.red.shade50,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                    color: _isCorrect ? Colors.green.shade200 : Colors.red.shade200,
                    width: 2
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _isCorrect ? Colors.green.shade100 : Colors.red.shade100,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                            _isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
                            color: _isCorrect ? Colors.green.shade700 : Colors.red.shade700,
                            size: 32
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          _isCorrect
                              ? (t?.excellentLetter ?? 'Excellent! 🎉')
                              : 'You wrote "$_recognizedText". Try writing "${widget.letter}"',
                          style: TextStyle(
                            color: _isCorrect ? Colors.green.shade800 : Colors.red.shade800,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Confidence Bar
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                              'Accuracy Score',
                              style: TextStyle(color: _textMutedColor, fontSize: 13, fontWeight: FontWeight.w600)
                          ),
                          Text(
                              '${(_confidence * 100).toInt()}%',
                              style: TextStyle(
                                  color: _confidence > 0.7 ? Colors.green.shade700 : Colors.orange.shade700,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold
                              )
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: _confidence,
                          minHeight: 8,
                          backgroundColor: Colors.white,
                          valueColor: AlwaysStoppedAnimation<Color>(
                              _confidence > 0.7 ? Colors.green.shade500 : Colors.orange.shade500
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Feedback Buttons
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: OutlinedButton(
                            onPressed: _clearDrawing,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _textColor,
                              side: BorderSide(color: Colors.grey.shade300, width: 2),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            child: Text(t?.tryAgain ?? 'Try Again', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      if (_isCorrect)
                        Expanded(
                          child: SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: widget.onComplete,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _primaryColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              child: Text(t?.nextLetter ?? 'Next Letter', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}