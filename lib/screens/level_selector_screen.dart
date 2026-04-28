import 'package:flutter/material.dart';
import '../services/lesson_service.dart';
import '../services/progress_service.dart';
import 'level_player_screen.dart';
import '../../l10n/app_localizations.dart';

class LevelSelectorScreen extends StatefulWidget {
  final String lessonId;
  final String lessonTitle;
  final String languageCode;
  final String learningLanguage;
  final String appLanguage;

  const LevelSelectorScreen({
    super.key,
    required this.lessonId,
    required this.lessonTitle,
    required this.languageCode,
    required this.learningLanguage,
    required this.appLanguage,
  });

  @override
  State<LevelSelectorScreen> createState() => _LevelSelectorScreenState();
}

class _LevelSelectorScreenState extends State<LevelSelectorScreen> {
  final LessonService _service = LessonService();
  final ProgressService _progressService = ProgressService();
  List<Map<String, dynamic>> _levels = [];
  Map<String, int> _levelStars = {};  // Store stars for each level
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final levels = await _service.getLevels(widget.lessonId);

      // Load stars for each level
      Map<String, int> starsMap = {};
      for (var level in levels) {
        final stars = await _progressService.getLevelStars(widget.languageCode, widget.lessonId, level['id']);
        starsMap[level['id']] = stars;
      }

      setState(() {
        _levels = levels;
        _levelStars = starsMap;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = "Failed to load levels: $e";
        _loading = false;
      });
    }
  }

  bool _isLevelUnlocked(int index) {
    if (index == 0) return true; // First level is always unlocked

    // Check if previous level has at least 1 star (completed)
    final previousLevel = _levels[index - 1];
    final previousStars = _levelStars[previousLevel['id']] ?? 0;
    return previousStars > 0;
  }

  bool _isLevelCompleted(String levelId) {
    return (_levelStars[levelId] ?? 0) > 0;
  }

  int _getLevelStars(String levelId) {
    return _levelStars[levelId] ?? 0;
  }

  void _openLevel(Map<String, dynamic> level, int index) async {
    if (!_isLevelUnlocked(index)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🔒 Complete the previous level first!'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LevelPlayerScreen(
          lessonId: widget.lessonId,
          levelId: level['id'],
          levelTitle: level['title'] ?? 'Level ${level['order']}',
          languageCode: widget.languageCode,
          learningLanguage: widget.learningLanguage,
          appLanguage: widget.appLanguage,
          onLevelComplete: (int stars) async {
            // Save stars when level is completed
            await _progressService.saveLevelStars(
                widget.languageCode,
                widget.lessonId,
                level['id'],
                stars
            );
            _loadData(); // Refresh after completion
          },
        ),
      ),
    );
  }

  Widget _buildStarRating(int stars) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (index) {
        return Icon(
          index < stars ? Icons.star : Icons.star_border,
          color: Colors.amber,
          size: 16,
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0F0D),
        appBar: AppBar(
          title: Text(widget.lessonTitle, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF1A2A30),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: const Center(child: CircularProgressIndicator(color: Colors.orange)),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0F0D),
        appBar: AppBar(
          title: Text(widget.lessonTitle, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF1A2A30),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 60, color: Colors.red),
              const SizedBox(height: 16),
              Text(_error!, style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _loadData,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_levels.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0F0D),
        appBar: AppBar(
          title: Text(widget.lessonTitle, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF1A2A30),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Text(
            t?.noLevelsFound ?? 'No levels found',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0A0F0D),
      appBar: AppBar(
        title: Text(widget.lessonTitle, style: const TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF1A2A30),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          // Progress Header
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.orange.shade800, Colors.orange.shade600],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.flag, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.lessonTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_levels.length} levels • ${_levels.where((l) => _isLevelCompleted(l['id'])).length} completed',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Levels List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _levels.length,
              itemBuilder: (context, index) {
                final level = _levels[index];
                final isUnlocked = _isLevelUnlocked(index);
                final isCompleted = _isLevelCompleted(level['id']);
                final stars = _getLevelStars(level['id']);

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: isUnlocked
                        ? (isCompleted ? const Color(0xFF1A2A30) : const Color(0xFF2A3A40))
                        : const Color(0xFF1A1A1A),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _openLevel(level, index),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            // Level Number/Icon
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                gradient: isUnlocked && !isCompleted
                                    ? LinearGradient(
                                  colors: [Colors.orange.shade800, Colors.orange.shade600],
                                )
                                    : null,
                                color: isUnlocked
                                    ? (isCompleted ? Colors.green.withOpacity(0.2) : Colors.orange.withOpacity(0.2))
                                    : Colors.grey.withOpacity(0.1),
                                shape: BoxShape.circle,
                                border: isUnlocked && !isCompleted
                                    ? Border.all(color: Colors.orange, width: 2)
                                    : null,
                              ),
                              child: Center(
                                child: isCompleted
                                    ? const Icon(Icons.check_circle, color: Colors.green, size: 32)
                                    : Text(
                                  '${level['order']}',
                                  style: TextStyle(
                                    color: isUnlocked ? Colors.orange : Colors.grey,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            // Level Info
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    level['title'] ?? 'Level ${level['order']}',
                                    style: TextStyle(
                                      color: isUnlocked ? Colors.white : Colors.grey,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  // Stars or Status
                                  if (isCompleted)
                                    _buildStarRating(stars)
                                  else
                                    Text(
                                      isUnlocked ? '🎯 Ready to start' : '🔒 Complete previous level first',
                                      style: TextStyle(
                                        color: isUnlocked ? Colors.orange.shade300 : Colors.grey.shade600,
                                        fontSize: 12,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            // Action Button
                            if (isUnlocked && !isCompleted)
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.play_arrow, color: Colors.orange, size: 24),
                              ),
                            if (isCompleted)
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.green.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.replay, color: Colors.green, size: 20),
                              ),
                            if (!isUnlocked)
                              const Icon(Icons.lock, color: Colors.grey, size: 24),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}