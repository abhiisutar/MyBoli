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
  int _strokeCount = 0;

  // TTS for pronunciation
  late FlutterTts _flutterTts;
  bool _isSpeaking = false;

  // Guards and debouncers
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
        print("📱 Model downloaded status: $isDownloaded");
      } catch (e) {
        print("⚠️ Could not check model status: $e");
      }

      if (!isDownloaded) {
        setState(() => _modelStatus = "Downloading model for ${widget.languageCode}...");
        print("📥 Attempting to download model for: $mlLang");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Downloading ${widget.languageCode} handwriting model...'), duration: const Duration(seconds: 3)),
          );
        }
        final success = await _modelManager!.downloadModel(mlLang, isWifiRequired: false);
        if (!success) throw Exception("Download failed for $mlLang");
        print("✅ Model downloaded successfully");
      } else {
        print("✅ Model already exists");
      }

      setState(() => _modelStatus = "Initializing recognizer...");
      _recognizer = mlkit.DigitalInkRecognizer(languageCode: mlLang);
      if (mounted) {
        setState(() {
          _modelReady = true;
          _modelStatus = "";
        });
      }
      print("✅ ML Kit Recognizer ready");
    } catch (e) {
      print("❌ FATAL: Model initialization failed: $e");
      setState(() {
        _modelReady = false;
        _modelStatus = "Failed to load model";
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load language model: ${e.toString().substring(0, 100)}'), backgroundColor: Colors.red, duration: const Duration(seconds: 5)),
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
        _strokeCount++;
        _isDrawing = false;
      });
      print("✏️ Stroke $_strokeCount completed. Total strokes: ${_allStrokes.length}");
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ML Model not ready yet. Please wait.')));
      return;
    }
    if (_allStrokes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please draw the letter first!')));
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
        if (score == 0.0 && isMatch) score = 0.85;
        setState(() {
          _recognizedText = topMatch.text;
          _confidence = score;
          _isCorrect = isMatch && score > 0.65;
          _showResult = true;
          _isRecognizing = false;
        });
        print("🎯 Recognition result: ${topMatch.text} (Score: ${topMatch.score})");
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
      print("Recognition error: $e");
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
        _allStrokes.removeLast();
        _strokeCount--;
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

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0F0D),
      appBar: AppBar(
        title: Text('${t?.write ?? 'Write'} "${widget.letter}"'),
        backgroundColor: const Color(0xFF1A2A30),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            onPressed: _clearDrawing,
            tooltip: 'Clear all',
          ),
        ],
      ),
      body: Column(
        children: [
          Stack(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                margin: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A2A30),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _isDrawing ? Colors.orange : Colors.transparent, width: 2),
                ),
                child: Column(
                  children: [
                    Text(t?.writeThisLetter ?? 'Write this letter:', style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 10),
                    Text(widget.letter, style: TextStyle(fontSize: 64, fontWeight: FontWeight.bold, color: _isDrawing ? Colors.orange : Colors.white)),
                    if (_strokeCount > 0 && !_showResult)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(color: Colors.orange.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                        child: Text('Strokes: $_strokeCount', style: const TextStyle(color: Colors.orange, fontSize: 12)),
                      ),
                    if (!_modelReady && _modelStatus.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: Colors.orange.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.orange)),
                            const SizedBox(width: 8),
                            Text(_modelStatus, style: const TextStyle(color: Colors.orange, fontSize: 11)),
                          ],
                        ),
                      ),
                    if (!_modelReady && _modelStatus.contains("Failed"))
                      TextButton(onPressed: _retryDownload, child: const Text('Retry Download', style: TextStyle(color: Colors.orange))),
                  ],
                ),
              ),
              Positioned(
                top: 24,
                left: 24,
                child: GestureDetector(
                  onTap: _speakLetter,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.orange.withOpacity(0.2), shape: BoxShape.circle),
                    child: Icon(_isSpeaking ? Icons.stop : Icons.volume_up, color: Colors.orange, size: 20),
                  ),
                ),
              ),
            ],
          ),

          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10)]),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: DrawingCanvas(
                  penColor: Colors.black,
                  strokeWidth: 8.0,
                  enabled: _modelReady && !_showResult,
                  externalStrokes: _allStrokes,
                  onStrokeStart: _onStrokeStart,
                  onStrokeComplete: _onStrokeComplete,
                ),
              ),
            ),
          ),

          if (!_showResult && _modelReady)
            Container(
              margin: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _undoLastStroke,
                      icon: const Icon(Icons.undo, size: 20),
                      label: const Text('Undo'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.orange,
                        side: const BorderSide(color: Colors.orange),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: _strokeCount == 0 ? null : _checkLetter,
                      icon: const Icon(Icons.check, size: 20),
                      label: const Text('Check Letter'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (_showResult)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isCorrect ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _isCorrect ? Colors.green : Colors.red),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(_isCorrect ? Icons.check_circle : Icons.cancel, color: _isCorrect ? Colors.green : Colors.red, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _isCorrect ? (t?.excellentLetter ?? 'Excellent! 🎉') : 'You wrote "$_recognizedText". Try writing "${widget.letter}"',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: _confidence,
                      minHeight: 8,
                      backgroundColor: Colors.grey.shade800,
                      valueColor: AlwaysStoppedAnimation<Color>(_confidence > 0.7 ? Colors.green : Colors.orange),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('ML Confidence: ${(_confidence * 100).toInt()}%', style: TextStyle(color: _confidence > 0.7 ? Colors.green : Colors.orange, fontSize: 12)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _clearDrawing,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.orange,
                            side: const BorderSide(color: Colors.orange),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                          ),
                          child: Text(t?.tryAgain ?? 'Try Again'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (_isCorrect)
                        Expanded(
                          child: ElevatedButton(
                            onPressed: widget.onComplete,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                            ),
                            child: Text(t?.nextLetter ?? 'Next Letter ➡'),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}